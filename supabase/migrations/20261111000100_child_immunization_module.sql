-- Child Immunization Module, part 2 of 2.
--
-- Roles and permissions (spec section 4):
--   Parent : view own children's profile, record and schedule only.
--   BHW    : create/update child profiles and initialize the immunization
--            record (schedule rows). Cannot record administration.
--   Nurse  : record vaccine administration; correct entries with an
--            audit-trail reason. Cannot create or edit child profiles.
--   Admin  : read-only oversight of clinical data.
--   Nobody : deletes a child profile or a clinical vaccination entry.
--
-- These policies are the backend enforcement. The app's repository
-- checks the same rules (lib/services/immunization_permissions.dart).

-- ---------------------------------------------------------------------------
-- 1. Child registration fields (Child Immunization Record header)
-- ---------------------------------------------------------------------------
ALTER TABLE children
  ADD COLUMN IF NOT EXISTS address         TEXT,
  ADD COLUMN IF NOT EXISTS mother_name     TEXT,
  ADD COLUMN IF NOT EXISTS father_name     TEXT,
  ADD COLUMN IF NOT EXISTS birth_height_cm NUMERIC(5,2) CHECK (birth_height_cm IS NULL OR birth_height_cm BETWEEN 20 AND 70),
  ADD COLUMN IF NOT EXISTS birth_weight_kg NUMERIC(5,3) CHECK (birth_weight_kg IS NULL OR birth_weight_kg BETWEEN 0.3 AND 7),
  ADD COLUMN IF NOT EXISTS health_center   TEXT,
  ADD COLUMN IF NOT EXISTS family_number   TEXT;

ALTER TABLE children
  ADD CONSTRAINT children_dob_not_future CHECK (date_of_birth <= CURRENT_DATE) NOT VALID;

-- ---------------------------------------------------------------------------
-- 2. Configurable schedule: align the vaccine catalog with the DOH card.
--    Visits: birth, 1st 1½ mo (42 d), 2nd 2½ mo (70 d), 3rd 3½ mo (98 d),
--            4th 9 mo (270 d), 5th 1 yr (365 d).
--    Validate against current official PH guidelines before deployment.
-- ---------------------------------------------------------------------------
UPDATE vaccines SET recommended_age = '1½ months' WHERE age_in_days = 42;
UPDATE vaccines SET recommended_age = '2½ months' WHERE age_in_days = 70;
UPDATE vaccines SET recommended_age = '3½ months' WHERE age_in_days = 98;

UPDATE vaccines SET description = 'Tuberculosis (TB)'                                   WHERE vaccine_name = 'BCG';
UPDATE vaccines SET description = 'Hepatitis B'                                         WHERE vaccine_name = 'Hepatitis B';
UPDATE vaccines SET description = 'Diphtheria, tetanus, pertussis, pneumonia, meningitis, hepatitis' WHERE vaccine_name = 'Pentavalent';
UPDATE vaccines SET description = 'Polio'                                               WHERE vaccine_name IN ('OPV', 'IPV');
UPDATE vaccines SET description = 'Pneumonia, meningitis'                               WHERE vaccine_name = 'PCV';
UPDATE vaccines SET description = 'Measles, mumps, rubella (German measles)'            WHERE vaccine_name = 'MMR';

INSERT INTO vaccines (vaccine_name, description, recommended_age, dose_number, age_in_days)
SELECT 'IPV', 'Polio', '9 months', 2, 270
WHERE NOT EXISTS (SELECT 1 FROM vaccines WHERE vaccine_name = 'IPV' AND dose_number = 2);

INSERT INTO vaccines (vaccine_name, description, recommended_age, dose_number, age_in_days)
SELECT 'MMR', 'Measles, mumps, rubella (German measles)', '1 year', 2, 365
WHERE NOT EXISTS (SELECT 1 FROM vaccines WHERE vaccine_name = 'MMR' AND dose_number = 2);

CREATE UNIQUE INDEX IF NOT EXISTS vaccines_name_dose_uniq
  ON vaccines (vaccine_name, dose_number);

-- Backfill the new doses into existing children's immunization records.
INSERT INTO immunization_schedules (child_id, vaccine_id, scheduled_date, status)
SELECT c.id, v.id, c.date_of_birth + v.age_in_days, 'upcoming'
FROM children c
CROSS JOIN vaccines v
WHERE v.is_active
  AND NOT EXISTS (
    SELECT 1 FROM immunization_schedules s
    WHERE s.child_id = c.id AND s.vaccine_id = v.id
  );

CREATE UNIQUE INDEX IF NOT EXISTS immunization_schedules_child_vaccine_uniq
  ON immunization_schedules (child_id, vaccine_id);

-- The record card shows the actual date ("Petsa ng bakuna") and remarks
-- for each dose, so they are kept on the dose row as well.
ALTER TABLE immunization_schedules
  ADD COLUMN IF NOT EXISTS date_given DATE,
  ADD COLUMN IF NOT EXISTS remarks    TEXT;

-- ---------------------------------------------------------------------------
-- 3. Clinical entries are never deleted. A correction voids them instead.
-- ---------------------------------------------------------------------------
ALTER TABLE immunization_records
  ADD COLUMN IF NOT EXISTS voided_at   TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS void_reason TEXT;

-- Duplicate-dose guard: at most one active entry per child per dose.
CREATE UNIQUE INDEX IF NOT EXISTS immunization_records_active_dose_uniq
  ON immunization_records (child_id, vaccine_id)
  WHERE voided_at IS NULL;

CREATE OR REPLACE FUNCTION validate_immunization_record()
RETURNS trigger AS $$
DECLARE
  dob DATE;
BEGIN
  SELECT date_of_birth INTO dob FROM children WHERE id = NEW.child_id;
  IF NEW.date_given IS NOT NULL THEN
    IF NEW.date_given > CURRENT_DATE THEN
      RAISE EXCEPTION 'Vaccination date cannot be in the future';
    END IF;
    IF NEW.date_given < dob THEN
      RAISE EXCEPTION 'Vaccination date cannot be before date of birth';
    END IF;
  END IF;
  IF TG_OP = 'UPDATE' THEN
    -- Identity of a clinical entry is immutable.
    IF NEW.child_id <> OLD.child_id OR NEW.vaccine_id <> OLD.vaccine_id
       OR NEW.recorded_by IS DISTINCT FROM OLD.recorded_by THEN
      RAISE EXCEPTION 'child, vaccine and recorder of a vaccination entry cannot change';
    END IF;
    IF OLD.voided_at IS NOT NULL THEN
      RAISE EXCEPTION 'A voided vaccination entry cannot be edited';
    END IF;
    IF NEW.voided_at IS NOT NULL AND coalesce(trim(NEW.void_reason), '') = '' THEN
      RAISE EXCEPTION 'A reason is required to void a vaccination entry';
    END IF;
  END IF;
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS immunization_records_validate ON immunization_records;
CREATE TRIGGER immunization_records_validate
  BEFORE INSERT OR UPDATE ON immunization_records
  FOR EACH ROW EXECUTE FUNCTION validate_immunization_record();

CREATE OR REPLACE FUNCTION forbid_clinical_delete()
RETURNS trigger AS $$
BEGIN
  RAISE EXCEPTION '% rows cannot be deleted; use a correction instead', TG_TABLE_NAME;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS immunization_records_no_delete ON immunization_records;
CREATE TRIGGER immunization_records_no_delete
  BEFORE DELETE ON immunization_records
  FOR EACH ROW EXECUTE FUNCTION forbid_clinical_delete();

-- ---------------------------------------------------------------------------
-- 4. Audit trail: user, timestamp, reason, before and after values.
-- ---------------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE amendment_action AS ENUM ('correction', 'reversal');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS vaccination_amendments (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  child_id            UUID NOT NULL REFERENCES children(id),
  schedule_id         UUID NOT NULL REFERENCES immunization_schedules(id),
  vaccine_id          UUID NOT NULL REFERENCES vaccines(id),
  vaccine_name        TEXT,
  action              amendment_action NOT NULL,
  previous_date_given DATE,
  new_date_given      DATE,
  previous_remarks    TEXT,
  new_remarks         TEXT,
  reason              TEXT NOT NULL CHECK (length(trim(reason)) > 0),
  amended_by          UUID NOT NULL REFERENCES users(id),
  amended_by_name     TEXT,
  amended_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS vaccination_amendments_child_idx
  ON vaccination_amendments (child_id, amended_at DESC);

DROP TRIGGER IF EXISTS vaccination_amendments_no_delete ON vaccination_amendments;
CREATE TRIGGER vaccination_amendments_no_delete
  BEFORE DELETE ON vaccination_amendments
  FOR EACH ROW EXECUTE FUNCTION forbid_clinical_delete();

-- ---------------------------------------------------------------------------
-- 5. Row-level security
-- ---------------------------------------------------------------------------
ALTER TABLE vaccines ENABLE ROW LEVEL SECURITY;
ALTER TABLE vaccination_amendments ENABLE ROW LEVEL SECURITY;

-- Who may see a child (and so its record, schedule and audit trail).
CREATE OR REPLACE FUNCTION can_view_child(p_child_id UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM children c
    WHERE c.id = p_child_id
      AND (
        c.parent_id = auth.uid()
        OR get_user_role() = 'admin'
        OR (get_user_role() IN ('bhw', 'nurse') AND c.barangay_id IN (
          SELECT barangay_id FROM users WHERE id = auth.uid()
        ))
      )
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public;

-- Vaccine catalog: readable by any signed-in user; managed via migrations.
DROP POLICY IF EXISTS vaccines_select ON vaccines;
CREATE POLICY vaccines_select ON vaccines FOR SELECT TO authenticated USING (true);

-- Children ------------------------------------------------------------------
DROP POLICY IF EXISTS children_select ON children;
DROP POLICY IF EXISTS children_insert ON children;
DROP POLICY IF EXISTS children_update ON children;

CREATE POLICY children_select ON children FOR SELECT USING (can_view_child(id));

CREATE POLICY children_insert ON children FOR INSERT WITH CHECK (
  get_user_role() = 'bhw' AND registered_by = auth.uid()
);

CREATE POLICY children_update ON children FOR UPDATE
  USING (get_user_role() = 'bhw' AND can_view_child(id))
  WITH CHECK (get_user_role() = 'bhw');
-- No DELETE policy: no role can delete a child profile.

-- Immunization record structure (schedule rows) -----------------------------
DROP POLICY IF EXISTS schedules_select ON immunization_schedules;
DROP POLICY IF EXISTS schedules_insert ON immunization_schedules;
DROP POLICY IF EXISTS schedules_update ON immunization_schedules;

CREATE POLICY schedules_select ON immunization_schedules FOR SELECT
  USING (can_view_child(child_id));

-- The BHW initializes the vaccine rows and dose structure.
CREATE POLICY schedules_insert ON immunization_schedules FOR INSERT
  WITH CHECK (get_user_role() = 'bhw' AND can_view_child(child_id));

-- The nurse updates status, actual date, remarks and return dates.
CREATE POLICY schedules_update ON immunization_schedules FOR UPDATE
  USING (get_user_role() = 'nurse' AND can_view_child(child_id))
  WITH CHECK (get_user_role() = 'nurse');

-- Vaccine administration entries ---------------------------------------------
DROP POLICY IF EXISTS records_select ON immunization_records;
DROP POLICY IF EXISTS records_insert ON immunization_records;
DROP POLICY IF EXISTS records_update ON immunization_records;

CREATE POLICY records_select ON immunization_records FOR SELECT
  USING (can_view_child(child_id));

CREATE POLICY records_insert ON immunization_records FOR INSERT
  WITH CHECK (
    get_user_role() = 'nurse'
    AND recorded_by = auth.uid()
    AND can_view_child(child_id)
  );

CREATE POLICY records_update ON immunization_records FOR UPDATE
  USING (get_user_role() = 'nurse' AND can_view_child(child_id))
  WITH CHECK (get_user_role() = 'nurse');

-- Audit trail ----------------------------------------------------------------
DROP POLICY IF EXISTS amendments_select ON vaccination_amendments;
DROP POLICY IF EXISTS amendments_insert ON vaccination_amendments;

CREATE POLICY amendments_select ON vaccination_amendments FOR SELECT
  USING (can_view_child(child_id));

CREATE POLICY amendments_insert ON vaccination_amendments FOR INSERT
  WITH CHECK (
    get_user_role() = 'nurse'
    AND amended_by = auth.uid()
    AND can_view_child(child_id)
  );
-- No UPDATE/DELETE policies: audit rows are append-only.

-- Realtime: parents' read-only views refresh after a nurse saves.
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE vaccination_amendments;
EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL; END $$;
