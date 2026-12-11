-- Child Immunization Module, part 1 of 2: add the Nurse role.
--
-- Postgres cannot use a new enum value in the same transaction that adds
-- it, so this runs as its own migration before the policies that reference
-- 'nurse'.
ALTER TYPE user_role ADD VALUE IF NOT EXISTS 'nurse' BEFORE 'admin';
