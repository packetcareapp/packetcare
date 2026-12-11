-- Allow nurses to self-register while keeping staff accounts pending approval.
DROP POLICY IF EXISTS users_insert ON public.users;
CREATE POLICY users_insert ON public.users FOR INSERT
  WITH CHECK (
    id = (select auth.uid())
    AND (
      (role = 'parent' AND status = 'active')
      OR (role = 'bhw' AND status = 'pending')
      OR (role = 'nurse' AND status = 'pending')
    )
  );
