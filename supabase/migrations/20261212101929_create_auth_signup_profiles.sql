CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA private TO supabase_auth_admin;

CREATE OR REPLACE FUNCTION private.handle_new_self_registration()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  registration_role TEXT;
  profile_name TEXT;
BEGIN
  -- Auth-trigger calls have no end-user JWT; bind the profile to NEW.id.
  IF NEW.raw_user_meta_data ->> 'packetcare_self_registration'
    IS DISTINCT FROM 'true' THEN
    RETURN NEW;
  END IF;

  -- Metadata is user-editable, so role and status are constrained here.
  registration_role := NEW.raw_user_meta_data ->> 'role';
  IF registration_role IS NULL
    OR registration_role NOT IN ('parent', 'bhw', 'nurse') THEN
    RAISE EXCEPTION 'Invalid self-registration role';
  END IF;

  profile_name := NULLIF(
    BTRIM(NEW.raw_user_meta_data ->> 'full_name'),
    ''
  );
  IF profile_name IS NULL THEN
    RAISE EXCEPTION 'A full name is required for self-registration';
  END IF;

  INSERT INTO public.users (
    id,
    full_name,
    email,
    username,
    contact_number,
    role,
    status,
    barangay_id,
    purok_id
  )
  VALUES (
    NEW.id,
    profile_name,
    CASE
      WHEN NEW.email ILIKE '%@paketcare.local' THEN NULL
      ELSE NEW.email
    END,
    NULLIF(NEW.raw_user_meta_data ->> 'username', ''),
    NULLIF(NEW.raw_user_meta_data ->> 'contact_number', ''),
    registration_role::public.user_role,
    CASE
      WHEN registration_role = 'parent' THEN 'active'::public.account_status
      ELSE 'pending'::public.account_status
    END,
    NULLIF(NEW.raw_user_meta_data ->> 'barangay_id', ''),
    NULLIF(NEW.raw_user_meta_data ->> 'purok_id', '')
  );

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.handle_new_self_registration()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.handle_new_self_registration()
  TO supabase_auth_admin;

DROP TRIGGER IF EXISTS on_auth_user_created_packetcare_profile
  ON auth.users;
CREATE TRIGGER on_auth_user_created_packetcare_profile
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION private.handle_new_self_registration();
