BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(5);

INSERT INTO auth.users (id) VALUES
  ('30000000-0000-0000-0000-000000000001'),
  ('30000000-0000-0000-0000-000000000002'),
  ('30000000-0000-0000-0000-000000000003'),
  ('30000000-0000-0000-0000-000000000004');

INSERT INTO public.barangays (id, name, municipality)
VALUES
  ('test-notification-a', 'Test Notification A', 'Test Municipality'),
  ('test-notification-b', 'Test Notification B', 'Test Municipality');

INSERT INTO public.users (id, full_name, role, status, barangay_id)
VALUES
  ('30000000-0000-0000-0000-000000000001', 'Notification BHW', 'bhw', 'active', 'test-notification-a'),
  ('30000000-0000-0000-0000-000000000002', 'Same Barangay Parent', 'parent', 'active', 'test-notification-a'),
  ('30000000-0000-0000-0000-000000000003', 'Other Barangay Parent', 'parent', 'active', 'test-notification-b'),
  ('30000000-0000-0000-0000-000000000004', 'Notification Admin', 'admin', 'active', 'test-notification-a');

INSERT INTO public.children (
  id,
  parent_id,
  full_name,
  date_of_birth,
  sex,
  barangay_id
)
VALUES
  ('40000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000002', 'Same Child', '2024-01-01', 'female', 'test-notification-a'),
  ('40000000-0000-0000-0000-000000000002', '30000000-0000-0000-0000-000000000003', 'Other Child', '2024-01-01', 'female', 'test-notification-b');

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000001', true);

SELECT extensions.lives_ok($$
  INSERT INTO public.notifications (
    id, user_id, child_id, title, message, notification_type, status
  ) VALUES (
    '50000000-0000-0000-0000-000000000001',
    '30000000-0000-0000-0000-000000000002',
    '40000000-0000-0000-0000-000000000001',
    'Overdue Alert',
    'Dose is overdue.',
    'overdue',
    'unread'
  )
$$, 'BHW can notify an active linked parent in the same barangay');

SELECT extensions.throws_ok($$
  INSERT INTO public.notifications (
    id, user_id, child_id, title, message, notification_type, status
  ) VALUES (
    '50000000-0000-0000-0000-000000000002',
    '30000000-0000-0000-0000-000000000003',
    '40000000-0000-0000-0000-000000000002',
    'Cross Barangay Alert',
    'Dose is overdue.',
    'overdue',
    'unread'
  )
$$, '42501', 'Cross-barangay insert denied');

SELECT set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000002', true);
SELECT extensions.is(
  (SELECT count(*)::integer FROM public.notifications WHERE user_id = '30000000-0000-0000-0000-000000000002'),
  1,
  'Parent can read their own notification'
);
SELECT extensions.lives_ok($$
  UPDATE public.notifications
  SET status = 'read'
  WHERE id = '50000000-0000-0000-0000-000000000001'
    AND user_id = '30000000-0000-0000-0000-000000000002'
$$, 'Parent can mark their own notification read');

SELECT set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-000000000003', true);
SELECT extensions.is(
  (SELECT count(*)::integer FROM public.notifications WHERE user_id = '30000000-0000-0000-0000-000000000003'),
  0,
  'Parent cannot read another parent''s notification'
);

ROLLBACK;
