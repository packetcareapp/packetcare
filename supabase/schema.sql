-- PAKET CARE Supabase PostgreSQL Schema with RLS
--
-- Fresh install: run this file, then every file in supabase/migrations/ in
-- name order (the Child Immunization Module adds the nurse role, card
-- fields, audit trail and the module's RLS policies).

CREATE TYPE user_role AS ENUM ('parent', 'bhw', 'admin');
CREATE TYPE account_status AS ENUM ('active', 'disabled', 'pending');
CREATE TYPE vaccine_status AS ENUM ('upcoming', 'due', 'completed', 'overdue');
CREATE TYPE sync_status AS ENUM ('synced', 'pending', 'failed');
CREATE TYPE notification_type AS ENUM ('reminder', 'due', 'overdue', 'update', 'system');
CREATE TYPE notification_status AS ENUM ('unread', 'read');
CREATE TYPE report_type AS ENUM ('immunization', 'coverage', 'defaulter', 'bhw_performance');
CREATE TYPE sync_action AS ENUM ('insert', 'update', 'delete');

-- Location ids are readable text keys shared with the app
-- (lib/data/locations/location_data.dart), e.g. 'brgy-mun-carmen-puyat'.
CREATE TABLE municipalities (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  province TEXT NOT NULL DEFAULT 'Surigao del Sur',
  is_primary BOOLEAN DEFAULT FALSE,
  target_coverage INT NOT NULL DEFAULT 80,
  current_coverage NUMERIC(5,2) DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE barangays (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  municipality TEXT NOT NULL,
  municipality_id TEXT REFERENCES municipalities(id),
  child_count INT DEFAULT 0,
  coverage_percent NUMERIC(5,2),
  assigned_bhw TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE puroks (
  id TEXT PRIMARY KEY,
  barangay_id TEXT NOT NULL REFERENCES barangays(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE users (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  email TEXT,
  username TEXT UNIQUE,
  contact_number TEXT,
  role user_role NOT NULL DEFAULT 'parent',
  municipality_id TEXT REFERENCES municipalities(id),
  barangay_id TEXT REFERENCES barangays(id),
  purok_id TEXT REFERENCES puroks(id),
  status account_status NOT NULL DEFAULT 'active',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE children (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id UUID REFERENCES users(id),
  registered_by UUID REFERENCES users(id),
  full_name TEXT NOT NULL,
  date_of_birth DATE NOT NULL,
  sex TEXT NOT NULL,
  birthplace TEXT,
  barangay_id TEXT REFERENCES barangays(id),
  purok_id TEXT REFERENCES puroks(id),
  birth_history TEXT,
  guardian_name TEXT,
  contact_number TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE vaccines (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vaccine_name TEXT NOT NULL,
  description TEXT,
  recommended_age TEXT NOT NULL,
  dose_number INT NOT NULL DEFAULT 1,
  age_in_days INT NOT NULL,
  is_active BOOLEAN DEFAULT TRUE
);

CREATE TABLE immunization_schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  child_id UUID NOT NULL REFERENCES children(id) ON DELETE CASCADE,
  vaccine_id UUID NOT NULL REFERENCES vaccines(id),
  scheduled_date DATE NOT NULL,
  status vaccine_status NOT NULL DEFAULT 'upcoming',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE immunization_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  child_id UUID NOT NULL REFERENCES children(id) ON DELETE CASCADE,
  vaccine_id UUID NOT NULL REFERENCES vaccines(id),
  scheduled_date DATE,
  date_given DATE,
  recorded_by UUID REFERENCES users(id),
  verified_by UUID REFERENCES users(id),
  status vaccine_status NOT NULL DEFAULT 'upcoming',
  remarks TEXT,
  sync_status sync_status DEFAULT 'synced',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id UUID REFERENCES children(id),
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  notification_type notification_type NOT NULL,
  status notification_status NOT NULL DEFAULT 'unread',
  sent_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  generated_by UUID REFERENCES users(id),
  report_type report_type NOT NULL,
  date_from DATE,
  date_to DATE,
  barangay_id TEXT REFERENCES barangays(id),
  file_url TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE sync_queue (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  table_name TEXT NOT NULL,
  record_id TEXT NOT NULL,
  action_type sync_action NOT NULL,
  payload JSONB NOT NULL,
  sync_status sync_status NOT NULL DEFAULT 'pending',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  synced_at TIMESTAMPTZ
);

-- RLS Policies
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE children ENABLE ROW LEVEL SECURITY;
ALTER TABLE immunization_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE immunization_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE municipalities ENABLE ROW LEVEL SECURITY;
ALTER TABLE barangays ENABLE ROW LEVEL SECURITY;
ALTER TABLE puroks ENABLE ROW LEVEL SECURITY;
ALTER TABLE reports ENABLE ROW LEVEL SECURITY;

-- Role of the signed-in user. Only ACTIVE accounts get a role, so pending
-- (unapproved) or disabled accounts have no access through any policy.
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS user_role AS $$
  SELECT role FROM users WHERE id = auth.uid() AND status = 'active';
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public;

-- Users: read own profile; admin manages all
CREATE POLICY users_select ON users FOR SELECT USING (
  id = auth.uid() OR get_user_role() = 'admin'
);
CREATE POLICY users_update ON users FOR UPDATE USING (
  id = auth.uid() OR get_user_role() = 'admin'
);

-- Sign-up creates the caller's own profile. Parents are active at once;
-- a self-registered BHW stays 'pending' until an admin approves it.
-- Nurse and admin accounts cannot be self-created.
CREATE POLICY users_insert ON users FOR INSERT WITH CHECK (
  id = auth.uid()
  AND (
    (role = 'parent' AND status = 'active')
    OR (role = 'bhw' AND status = 'pending')
  )
);

-- Locations: readable by any signed-in user.
CREATE POLICY municipalities_select ON municipalities FOR SELECT TO authenticated USING (true);
CREATE POLICY barangays_select ON barangays FOR SELECT TO authenticated USING (true);
CREATE POLICY puroks_select ON puroks FOR SELECT TO authenticated USING (true);

-- Children: parent sees own; BHW sees assigned barangay; admin sees all
CREATE POLICY children_select ON children FOR SELECT USING (
  parent_id = auth.uid()
  OR get_user_role() = 'admin'
  OR (get_user_role() = 'bhw' AND barangay_id IN (
    SELECT barangay_id FROM users WHERE id = auth.uid()
  ))
);

CREATE POLICY children_insert ON children FOR INSERT WITH CHECK (
  get_user_role() IN ('parent', 'bhw', 'admin')
);

CREATE POLICY children_update ON children FOR UPDATE USING (
  parent_id = auth.uid()
  OR get_user_role() IN ('bhw', 'admin')
);

-- Seed the Barangay Puyat catchment (ids match the app's LocationData).
INSERT INTO municipalities (id, name, province, is_primary, target_coverage) VALUES
  ('mun-carmen', 'Carmen', 'Surigao del Sur', TRUE, 95);
INSERT INTO barangays (id, name, municipality, municipality_id) VALUES
  ('brgy-mun-carmen-puyat', 'Barangay Puyat', 'Carmen', 'mun-carmen');
INSERT INTO puroks (id, barangay_id, name)
SELECT 'purok-brgy-mun-carmen-puyat-' || n, 'brgy-mun-carmen-puyat', 'Purok ' || n
FROM generate_series(1, 7) AS n;

-- Seed DOH EPI vaccines
INSERT INTO vaccines (vaccine_name, description, recommended_age, dose_number, age_in_days) VALUES
  ('BCG', 'Bacillus Calmette-Guérin', 'At birth', 1, 0),
  ('Hepatitis B', 'Hepatitis B birth dose', 'At birth', 1, 0),
  ('Pentavalent', 'DPT-Hib-HepB', '6 weeks', 1, 42),
  ('Pentavalent', 'DPT-Hib-HepB', '10 weeks', 2, 70),
  ('Pentavalent', 'DPT-Hib-HepB', '14 weeks', 3, 98),
  ('OPV', 'Oral Polio Vaccine', '6 weeks', 1, 42),
  ('OPV', 'Oral Polio Vaccine', '10 weeks', 2, 70),
  ('OPV', 'Oral Polio Vaccine', '14 weeks', 3, 98),
  ('IPV', 'Inactivated Polio Vaccine', '14 weeks', 1, 98),
  ('PCV', 'Pneumococcal Conjugate Vaccine', '6 weeks', 1, 42),
  ('PCV', 'Pneumococcal Conjugate Vaccine', '10 weeks', 2, 70),
  ('PCV', 'Pneumococcal Conjugate Vaccine', '14 weeks', 3, 98),
  ('MMR', 'Measles-Mumps-Rubella', '9 months', 1, 270);
