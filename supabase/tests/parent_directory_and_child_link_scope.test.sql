BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(12);

INSERT INTO public.barangays (id, name, municipality)
VALUES
  ('test-parent-directory-a', 'Test Barangay A', 'Test Municipality'),
  ('test-parent-directory-b', 'Test Barangay B', 'Test Municipality');

INSERT INTO auth.users (id)
VALUES
  ('10000000-0000-0000-0000-000000000001'),
  ('10000000-0000-0000-0000-000000000002'),
  ('10000000-0000-0000-0000-000000000003'),
  ('10000000-0000-0000-0000-000000000004'),
  ('10000000-0000-0000-0000-000000000005');

INSERT INTO public.users (id, full_name, role, status, barangay_id)
VALUES
  (
    '10000000-0000-0000-0000-000000000001',
    'Directory Test BHW',
    'bhw',
    'active',
    'test-parent-directory-a'
  ),
  (
    '10000000-0000-0000-0000-000000000002',
    'Same Barangay Parent',
    'parent',
    'active',
    'test-parent-directory-a'
  ),
  (
    '10000000-0000-0000-0000-000000000003',
    'Inactive Parent',
    'parent',
    'disabled',
    'test-parent-directory-a'
  ),
  (
    '10000000-0000-0000-0000-000000000004',
    'Other Barangay Parent',
    'parent',
    'active',
    'test-parent-directory-b'
  ),
  (
    '10000000-0000-0000-0000-000000000005',
    'Deactivated Parent',
    'parent',
    'active',
    'test-parent-directory-a'
  );

UPDATE public.users
SET status = 'disabled'
WHERE id = '10000000-0000-0000-0000-000000000005';

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '10000000-0000-0000-0000-000000000001',
  true
);

SELECT extensions.is(
  (SELECT count(*)::integer FROM public.parent_directory),
  1,
  'BHW sees active parents in their barangay'
);
SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.parent_directory
    WHERE user_id = '10000000-0000-0000-0000-000000000003'
  ),
  0,
  'BHW cannot see inactive parents'
);
SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.parent_directory
    WHERE user_id = '10000000-0000-0000-0000-000000000004'
  ),
  0,
  'BHW cannot see parents in another barangay'
);
SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.parent_directory
    WHERE user_id = '10000000-0000-0000-0000-000000000005'
  ),
  0,
  'Directory removes parents when their account is deactivated'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '10000000-0000-0000-0000-000000000002',
  true
);
SELECT extensions.is(
  (SELECT count(*)::integer FROM public.parent_directory),
  0,
  'Parent accounts cannot browse the parent directory'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '10000000-0000-0000-0000-000000000001',
  true
);
INSERT INTO public.children (
  id,
  registered_by,
  full_name,
  date_of_birth,
  sex,
  barangay_id
)
VALUES (
  '20000000-0000-0000-0000-000000000005',
  '10000000-0000-0000-0000-000000000001',
  'Existing Unlinked Child',
  '2020-01-01',
  'female',
  'test-parent-directory-a'
);
SELECT extensions.lives_ok(
  $$
    INSERT INTO public.children (
      id,
      parent_id,
      registered_by,
      full_name,
      date_of_birth,
      sex,
      barangay_id
    )
    VALUES (
      '20000000-0000-0000-0000-000000000001',
      '10000000-0000-0000-0000-000000000002',
      '10000000-0000-0000-0000-000000000001',
      'Directory Test Child',
      '2020-01-01',
      'female',
      'test-parent-directory-a'
    )
  $$,
  'BHW can link a child to an active parent in their barangay'
);
SELECT extensions.throws_ok(
  $$
    INSERT INTO public.children (
      id,
      parent_id,
      registered_by,
      full_name,
      date_of_birth,
      sex,
      barangay_id
    )
    VALUES (
      '20000000-0000-0000-0000-000000000002',
      '10000000-0000-0000-0000-000000000004',
      '10000000-0000-0000-0000-000000000001',
      'Cross Barangay Child',
      '2020-01-01',
      'female',
      'test-parent-directory-a'
    )
  $$,
  '23514',
  'Linked parent must be an active parent in the child barangay.',
  'BHW cannot link a parent from another barangay'
);
SELECT extensions.throws_ok(
  $$
    INSERT INTO public.children (
      id,
      parent_id,
      registered_by,
      full_name,
      date_of_birth,
      sex,
      barangay_id
    )
    VALUES (
      '20000000-0000-0000-0000-000000000003',
      '10000000-0000-0000-0000-000000000003',
      '10000000-0000-0000-0000-000000000001',
      'Inactive Parent Child',
      '2020-01-01',
      'female',
      'test-parent-directory-a'
    )
  $$,
  '23514',
  'Linked parent must be an active parent in the child barangay.',
  'BHW cannot link an inactive parent'
);
SELECT extensions.throws_ok(
  $$
    INSERT INTO public.children (
      id,
      parent_id,
      registered_by,
      full_name,
      date_of_birth,
      sex,
      barangay_id
    )
    VALUES (
      '20000000-0000-0000-0000-000000000004',
      '10000000-0000-0000-0000-000000000004',
      '10000000-0000-0000-0000-000000000001',
      'Out of Area Child',
      '2020-01-01',
      'female',
      'test-parent-directory-b'
    )
  $$,
  '23514',
  'BHWs can only link parents in their assigned barangay.',
  'BHW cannot link a parent outside their assigned barangay'
);
SELECT extensions.lives_ok(
  $$
    UPDATE public.children
    SET parent_id = '10000000-0000-0000-0000-000000000002'
    WHERE id = '20000000-0000-0000-0000-000000000005'
  $$,
  'BHW can link an existing child to a same-barangay parent'
);
SELECT extensions.is(
  (
    SELECT parent_id::text
    FROM public.children
    WHERE id = '20000000-0000-0000-0000-000000000005'
  ),
  '10000000-0000-0000-0000-000000000002',
  'Existing child is linked to the selected parent'
);
SELECT extensions.throws_ok(
  $$
    UPDATE public.children
    SET parent_id = '10000000-0000-0000-0000-000000000004'
    WHERE id = '20000000-0000-0000-0000-000000000005'
  $$,
  '23514',
  'Linked parent must be an active parent in the child barangay.',
  'BHW cannot re-link an existing child across barangays'
);

SELECT * FROM extensions.finish();
ROLLBACK;
