-- Authenticated BHW/nurse reminder sender.
-- Validates scope before inserting, and does not expose broad notification write access.

CREATE OR REPLACE FUNCTION public.send_bhw_notification(
  p_child_id UUID,
  p_title TEXT,
  p_message TEXT,
  p_type notification_type DEFAULT 'overdue'
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor public.users%ROWTYPE;
  v_child public.children%ROWTYPE;
  v_recipient public.users%ROWTYPE;
  v_notification_id UUID;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_actor
  FROM public.users
  WHERE id = auth.uid()
    AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active sender account required.' USING ERRCODE = '42501';
  END IF;

  IF v_actor.role NOT IN ('bhw', 'nurse', 'admin') THEN
    RAISE EXCEPTION 'Sender is not allowed to create notifications.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_child
  FROM public.children
  WHERE id = p_child_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Child not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_actor.role IN ('bhw', 'nurse')
     AND v_child.barangay_id IS DISTINCT FROM v_actor.barangay_id THEN
    RAISE EXCEPTION 'Child is outside the sender barangay.' USING ERRCODE = '42501';
  END IF;

  IF v_child.parent_id IS NULL THEN
    RAISE EXCEPTION 'Child has no linked parent account.' USING ERRCODE = 'P0002';
  END IF;

  SELECT * INTO v_recipient
  FROM public.users
  WHERE id = v_child.parent_id
    AND role = 'parent'
    AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Linked parent account is not active.' USING ERRCODE = 'P0002';
  END IF;

  IF btrim(p_title) = '' OR btrim(p_message) = '' THEN
    RAISE EXCEPTION 'Notification title and message are required.' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.notifications (
    id,
    user_id,
    child_id,
    title,
    message,
    notification_type,
    status,
    sent_at,
    created_at
  ) VALUES (
    gen_random_uuid(),
    v_recipient.id,
    v_child.id,
    btrim(p_title),
    btrim(p_message),
    p_type,
    'unread',
    NOW(),
    NOW()
  )
  RETURNING id INTO v_notification_id;

  RETURN v_notification_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.send_bhw_notification(UUID, TEXT, TEXT, notification_type)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.send_bhw_notification(UUID, TEXT, TEXT, notification_type)
TO authenticated;
