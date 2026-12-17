-- Notification RLS: parents own their in-app history, while active staff can
-- create notifications only for a child in their role's authorized scope.

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE ON TABLE public.notifications TO authenticated;

DROP POLICY IF EXISTS notifications_select ON public.notifications;
DROP POLICY IF EXISTS notifications_insert ON public.notifications;
DROP POLICY IF EXISTS notifications_update ON public.notifications;

CREATE POLICY notifications_select
ON public.notifications
FOR SELECT
TO authenticated
USING (
  user_id = (SELECT auth.uid())
  OR get_user_role() = 'admin'
);

CREATE POLICY notifications_insert
ON public.notifications
FOR INSERT
TO authenticated
WITH CHECK (
  get_user_role() = 'admin'
  OR (
    get_user_role() IN ('bhw', 'nurse')
    AND child_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.children c
      JOIN public.users actor ON actor.id = (SELECT auth.uid())
      JOIN public.users recipient ON recipient.id = c.parent_id
      WHERE c.id = child_id
        AND c.parent_id = user_id
        AND c.barangay_id = actor.barangay_id
        AND recipient.status = 'active'
        AND actor.status = 'active'
    )
  )
);

CREATE POLICY notifications_update
ON public.notifications
FOR UPDATE
TO authenticated
USING (user_id = (SELECT auth.uid()) OR get_user_role() = 'admin')
WITH CHECK (user_id = (SELECT auth.uid()) OR get_user_role() = 'admin');
