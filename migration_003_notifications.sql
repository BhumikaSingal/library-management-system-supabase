-- Query name: Part 5 - Add Reservation Email Delivery Tracking
ALTER TABLE public.reservations
ADD COLUMN IF NOT EXISTS email_sent_at TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS email_error TEXT;
