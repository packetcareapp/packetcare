-- Close the unused sync_queue table from the public Data API.
-- Sync payloads are currently stored only in device-local SQLite.
ALTER TABLE public.sync_queue ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.sync_queue FROM anon, authenticated;

-- Pin function search paths so callers cannot redirect unqualified objects.
ALTER FUNCTION public.current_session_id()
  SET search_path = public, pg_temp;
ALTER FUNCTION public.protect_user_privileges()
  SET search_path = public, pg_temp;
ALTER FUNCTION public.validate_immunization_record()
  SET search_path = public, pg_temp;
ALTER FUNCTION public.forbid_clinical_delete()
  SET search_path = public, pg_temp;

-- Initialize auth helpers once per query instead of once per row.
DROP POLICY IF EXISTS users_select ON public.users;
CREATE POLICY users_select ON public.users FOR SELECT
  USING (id = (select auth.uid()) OR get_user_role() = 'admin');

DROP POLICY IF EXISTS users_update ON public.users;
CREATE POLICY users_update ON public.users FOR UPDATE
  USING (id = (select auth.uid()) OR get_user_role() = 'admin');

DROP POLICY IF EXISTS users_insert ON public.users;
CREATE POLICY users_insert ON public.users FOR INSERT
  WITH CHECK (
    id = (select auth.uid())
    AND (
      (role = 'parent' AND status = 'active')
      OR (role = 'bhw' AND status = 'pending')
    )
  );

DROP POLICY IF EXISTS children_select ON public.children;
CREATE POLICY children_select ON public.children FOR SELECT
  USING (can_view_child(id));

DROP POLICY IF EXISTS children_insert ON public.children;
CREATE POLICY children_insert ON public.children FOR INSERT
  WITH CHECK (
    get_user_role() = 'bhw'
    AND registered_by = (select auth.uid())
  );

DROP POLICY IF EXISTS children_update ON public.children;
CREATE POLICY children_update ON public.children FOR UPDATE
  USING (
    get_user_role() = 'bhw'
    AND can_view_child(id)
  )
  WITH CHECK (get_user_role() = 'bhw');

DROP POLICY IF EXISTS records_insert ON public.immunization_records;
CREATE POLICY records_insert ON public.immunization_records FOR INSERT
  WITH CHECK (
    get_user_role() = 'nurse'
    AND recorded_by = (select auth.uid())
    AND can_view_child(child_id)
  );

DROP POLICY IF EXISTS amendments_insert ON public.vaccination_amendments;
CREATE POLICY amendments_insert ON public.vaccination_amendments FOR INSERT
  WITH CHECK (
    get_user_role() = 'nurse'
    AND amended_by = (select auth.uid())
    AND can_view_child(child_id)
  );