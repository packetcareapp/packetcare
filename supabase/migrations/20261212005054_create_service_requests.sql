-- Community service requests for Barangay Puyat residents, BHW triage, and RHU oversight.

CREATE SEQUENCE IF NOT EXISTS public.service_request_ref_seq;

CREATE TABLE IF NOT EXISTS public.service_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reference_number TEXT NOT NULL UNIQUE DEFAULT (
    'PC-PUYAT-' || to_char(NOW(), 'YYYY') || '-' ||
    lpad(nextval('public.service_request_ref_seq')::text, 4, '0')
  ),
  resident_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  resident_name TEXT NOT NULL,
  contact_number TEXT,
  purok_name TEXT,
  child_id UUID REFERENCES public.children(id) ON DELETE SET NULL,
  child_name TEXT,
  type TEXT NOT NULL CHECK (
    type IN (
      'vaccineCertificate',
      'clinicAppointment',
      'homeVisit',
      'supplyMedicine',
      'recordCorrection',
      'generalInquiry'
    )
  ),
  notes TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'submitted' CHECK (
    status IN ('submitted', 'processing', 'ready', 'completed', 'rejected')
  ),
  staff_notes TEXT,
  rejection_reason TEXT,
  assigned_staff_name TEXT,
  submission_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_update TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS service_requests_resident_idx
  ON public.service_requests (resident_id, submission_date DESC);

CREATE INDEX IF NOT EXISTS service_requests_status_idx
  ON public.service_requests (status, submission_date DESC);

ALTER TABLE public.service_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS service_requests_select ON public.service_requests;
CREATE POLICY service_requests_select
  ON public.service_requests
  FOR SELECT
  TO authenticated
  USING (
    resident_id = (select auth.uid())
    OR get_user_role() IN ('bhw', 'nurse', 'admin')
  );

DROP POLICY IF EXISTS service_requests_insert ON public.service_requests;
CREATE POLICY service_requests_insert
  ON public.service_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    resident_id = (select auth.uid())
    AND status = 'submitted'
    AND (
      child_id IS NULL
      OR EXISTS (
        SELECT 1 FROM public.children c
        WHERE c.id = child_id AND c.parent_id = (select auth.uid())
      )
    )
  );

DROP POLICY IF EXISTS service_requests_staff_update ON public.service_requests;
CREATE POLICY service_requests_staff_update
  ON public.service_requests
  FOR UPDATE
  TO authenticated
  USING (get_user_role() IN ('bhw', 'nurse', 'admin'))
  WITH CHECK (get_user_role() IN ('bhw', 'nurse', 'admin'));

DROP POLICY IF EXISTS service_requests_resident_cancel ON public.service_requests;
CREATE POLICY service_requests_resident_cancel
  ON public.service_requests
  FOR UPDATE
  TO authenticated
  USING (
    resident_id = (select auth.uid())
    AND status = 'submitted'
  )
  WITH CHECK (
    resident_id = (select auth.uid())
    AND status = 'rejected'
  );

GRANT SELECT, INSERT, UPDATE ON TABLE public.service_requests TO authenticated;
GRANT USAGE, SELECT ON SEQUENCE public.service_request_ref_seq TO authenticated;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.service_requests;
EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL;
END $$;
