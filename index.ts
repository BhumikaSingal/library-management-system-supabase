import { createClient } from "npm:@supabase/supabase-js@2";

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return Response.json({ error: "Use POST." }, { status: 405 });
  }

  const webhookSecret = Deno.env.get("RESERVATION_WEBHOOK_SECRET");
  if (!webhookSecret || req.headers.get("x-webhook-secret") !== webhookSecret) {
    return Response.json({ error: "Unauthorized webhook." }, { status: 401 });
  }

  let reservationId: string | null = null;
  let adminClient: ReturnType<typeof createClient> | null = null;

  try {
    const payload = await req.json();
    const record = payload?.record;
    reservationId = typeof record?.id === "string" ? record.id : null;
    const oldRecord = payload?.old_record;

    // Only send when an open reservation becomes fulfilled.
    if (
      payload?.type !== "UPDATE" ||
      oldRecord?.status !== "open" ||
      record?.status !== "fulfilled" ||
      !record?.id
    ) {
      return Response.json({ message: "No email required." });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const resendApiKey = Deno.env.get("RESEND_API_KEY");
    const fromEmail = Deno.env.get("RESEND_FROM_EMAIL");

    if (!supabaseUrl || !serviceRoleKey || !resendApiKey || !fromEmail) {
      throw new Error("One or more required function secrets are missing.");
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    adminClient = supabase;

    const { data: reservation, error: reservationError } = await supabase
      .from("reservations")
      .select("id, member_id, book_id, status, email_sent_at")
      .eq("id", record.id)
      .single();

    if (reservationError || !reservation) {
      throw new Error("Could not find the reservation.");
    }

    if (reservation.status !== "fulfilled" || reservation.email_sent_at) {
      return Response.json({ message: "Already handled or not fulfilled." });
    }

    const { data: member, error: memberError } = await supabase
      .from("members")
      .select("auth_user_id")
      .eq("id", reservation.member_id)
      .single();

    if (memberError || !member?.auth_user_id) {
      throw new Error("The reservation's member has no linked Auth user.");
    }

    const { data: authResult, error: authError } =
      await supabase.auth.admin.getUserById(member.auth_user_id);

    if (authError || !authResult?.user?.email) {
      throw new Error("Could not find the member's email address.");
    }

    const { data: book, error: bookError } = await supabase
      .from("books")
      .select("title, author")
      .eq("id", reservation.book_id)
      .single();

    if (bookError || !book) {
      throw new Error("Could not find the reserved book.");
    }

    const recipient = authResult.user.email;
    const subject = `Your reserved book is available: ${book.title}`;
    const text =
      `Hello,\n\nThe book "${book.title}" by ${book.author} is now available ` +
      `because your reservation has been fulfilled.\n\nPlease contact the library ` +
      `to arrange collection.\n\nLibrary`;
    const html =
      `<p>Hello,</p><p>The book <strong>${escapeHtml(book.title)}</strong> by ` +
      `${escapeHtml(book.author)} is now available because your reservation has ` +
      `been fulfilled.</p><p>Please contact the library to arrange collection.</p><p>Library</p>`;

    const emailResponse = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${resendApiKey}`,
        "Content-Type": "application/json",
        "Idempotency-Key": `reservation-${reservation.id}`,
      },
      body: JSON.stringify({
        from: fromEmail,
        to: [recipient],
        subject,
        text,
        html,
      }),
    });

    if (!emailResponse.ok) {
      const details = await emailResponse.text();
      throw new Error(`Email provider rejected the request: ${details}`);
    }

    const { error: updateError } = await supabase
      .from("reservations")
      .update({ email_sent_at: new Date().toISOString(), email_error: null })
      .eq("id", reservation.id);

    if (updateError) {
      throw new Error("Email was accepted, but the reservation record could not be updated.");
    }

    return Response.json({ success: true, message: "Reservation email accepted." });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unknown error";
    console.error("Reservation email failed:", message);
    if (adminClient && reservationId) {
      await adminClient
        .from("reservations")
        .update({ email_error: message })
        .eq("id", reservationId);
    }
    return Response.json(
      { error: "Could not send reservation email.", details: message },
      { status: 500 },
    );
  }
});

function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, (char) => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;",
  })[char] ?? char);
}
