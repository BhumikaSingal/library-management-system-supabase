----------------------------------------------------------------------------
-- Create Reservations Table
-- ----------------------------------------------------------------------------

CREATE TABLE public.reservations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    member_id UUID NOT NULL
        REFERENCES public.members(id) ON DELETE CASCADE,

    book_id UUID NOT NULL
        REFERENCES public.books(id) ON DELETE CASCADE,

    reserved_on TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'fulfilled', 'cancelled')),

    notified_at TIMESTAMPTZ,

    CONSTRAINT reservations_notification_status_check
        CHECK (notified_at IS NULL OR status = 'fulfilled')
);

----------------------------------------------------------------------------
--  Prevent Duplicate Open Reservations
-- ----------------------------------------------------------------------------

CREATE UNIQUE INDEX reservations_one_open_per_member_book
ON public.reservations (member_id, book_id)
WHERE status = 'open';

----------------------------------------------------------------------------
--  Enable Reservations RLS
-- ----------------------------------------------------------------------------

ALTER TABLE public.reservations ENABLE ROW LEVEL SECURITY;
----------------------------------------------------------------------------
--  Reservations Own Rows Policy
-- ----------------------------------------------------------------------------
CREATE POLICY reservations_own_rows
ON public.reservations
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.members
        WHERE members.id = reservations.member_id
          AND members.auth_user_id = auth.uid()
    )
);
----------------------------------------------------------------------------
--  Reservations Insert Policy
-- ---------------------------------------------------------------------------
CREATE POLICY reservations_insert_own
ON public.reservations
FOR INSERT
TO authenticated
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM public.members
        WHERE members.id = reservations.member_id
          AND members.auth_user_id = auth.uid()
    )
);
----------------------------------------------------------------------------
--  Validate Book Is On Loan
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.check_book_is_on_loan()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM public.loans
        WHERE book_id = NEW.book_id
          AND returned_on IS NULL
    ) THEN
        RAISE EXCEPTION
            'This book cannot be reserved because it is not currently on loan.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER reservations_require_active_loan
BEFORE INSERT ON public.reservations
FOR EACH ROW
EXECUTE FUNCTION public.check_book_is_on_loan();

----------------------------------------------------------------------------
--  Fulfil Reservation On Book Return
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.fulfil_next_reservation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.returned_on IS NULL AND NEW.returned_on IS NOT NULL THEN

        UPDATE public.reservations
        SET status = 'fulfilled',
            notified_at = NOW()
        WHERE id = (
            SELECT id
            FROM public.reservations
            WHERE book_id = NEW.book_id
              AND status = 'open'
            ORDER BY reserved_on ASC
            LIMIT 1
        );

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER loan_return_fulfils_reservation
AFTER UPDATE OF returned_on ON public.loans
FOR EACH ROW
EXECUTE FUNCTION public.fulfil_next_reservation();
----------------------------------------------------------------------------
--  Reservations Migration Verification
-- ---------------------------------------------------------------------------

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = 'public'
          AND table_name = 'reservations'
    ) THEN
        RAISE EXCEPTION 'FAIL: reservations table missing';
    END IF;

    RAISE NOTICE 'PASS: reservations table exists';

    IF NOT EXISTS (
        SELECT 1
        FROM pg_indexes
        WHERE schemaname = 'public'
          AND indexname = 'reservations_one_open_per_member_book'
    ) THEN
        RAISE EXCEPTION 'FAIL: duplicate prevention index missing';
    END IF;

    RAISE NOTICE 'PASS: duplicate open reservations prevented';

    IF NOT (
        SELECT rowsecurity
        FROM pg_tables
        WHERE schemaname = 'public'
          AND tablename = 'reservations'
    ) THEN
        RAISE EXCEPTION 'FAIL: reservations RLS not enabled';
    END IF;

    RAISE NOTICE 'PASS: reservations RLS enabled';

    IF NOT EXISTS (
        SELECT 1
        FROM pg_trigger
        WHERE tgname = 'reservations_require_active_loan'
          AND NOT tgisinternal
    ) OR NOT EXISTS (
        SELECT 1
        FROM pg_trigger
        WHERE tgname = 'loan_return_fulfils_reservation'
          AND NOT tgisinternal
    ) THEN
        RAISE EXCEPTION 'FAIL: reservation triggers missing';
    END IF;

    RAISE NOTICE 'PASS: reservation triggers exist';
END;
$$;

