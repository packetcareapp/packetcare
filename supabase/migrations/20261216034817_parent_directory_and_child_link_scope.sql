-- Keep the directory separate so BHWs can see only the fields needed to link
-- a child without broadening access to the users table.
CREATE TABLE public.parent_directory (
  user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  contact_number TEXT,
  barangay_id TEXT REFERENCES public.barangays(id)
);

CREATE INDEX parent_directory_barangay_id_idx
  ON public.parent_directory (barangay_id);

INSERT INTO public.parent_directory (user_id, full_name, contact_number, barangay_id)
SELECT id, full_name, contact_number, barangay_id
FROM public.users
WHERE role = 'parent'
  AND status = 'active';

ALTER TABLE public.parent_directory ENABLE ROW LEVEL SECURITY;

CREATE POLICY parent_directory_select ON public.parent_directory
  FOR SELECT TO authenticated
  USING (
    public.get_user_role() = 'admin'
    OR (
      public.get_user_role() = 'bhw'
      AND barangay_id = (
        SELECT caller.barangay_id
        FROM public.users AS caller
        WHERE caller.id = (SELECT auth.uid())
      )
    )
  );

REVOKE ALL ON public.parent_directory FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.parent_directory TO authenticated;

CREATE OR REPLACE FUNCTION private.sync_parent_directory()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.role = 'parent' AND NEW.status = 'active' THEN
    INSERT INTO public.parent_directory (
      user_id,
      full_name,
      contact_number,
      barangay_id
    )
    VALUES (
      NEW.id,
      NEW.full_name,
      NEW.contact_number,
      NEW.barangay_id
    )
    ON CONFLICT (user_id) DO UPDATE
    SET full_name = EXCLUDED.full_name,
        contact_number = EXCLUDED.contact_number,
        barangay_id = EXCLUDED.barangay_id;
  ELSE
    DELETE FROM public.parent_directory
    WHERE user_id = NEW.id;
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.sync_parent_directory()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER users_sync_parent_directory
  AFTER INSERT OR UPDATE OF full_name, contact_number, role, status, barangay_id
  ON public.users
  FOR EACH ROW
  EXECUTE FUNCTION private.sync_parent_directory();

CREATE OR REPLACE FUNCTION private.validate_child_parent_link()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF TG_OP = 'UPDATE'
     AND NEW.parent_id IS NOT DISTINCT FROM OLD.parent_id
     AND NEW.barangay_id IS NOT DISTINCT FROM OLD.barangay_id THEN
    RETURN NEW;
  END IF;

  IF NEW.parent_id IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.users AS parent
    WHERE parent.id = NEW.parent_id
      AND parent.role = 'parent'
      AND parent.status = 'active'
      AND parent.barangay_id = NEW.barangay_id
  ) THEN
    RAISE EXCEPTION 'Linked parent must be an active parent in the child barangay.'
      USING ERRCODE = '23514';
  END IF;

  IF public.get_user_role() = 'bhw'
     AND NOT EXISTS (
       SELECT 1
       FROM public.users AS bhw
       WHERE bhw.id = (SELECT auth.uid())
         AND bhw.status = 'active'
         AND bhw.barangay_id = NEW.barangay_id
     ) THEN
    RAISE EXCEPTION 'BHWs can only link parents in their assigned barangay.'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.validate_child_parent_link()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS children_validate_parent_link ON public.children;
CREATE TRIGGER children_validate_parent_link
  BEFORE INSERT OR UPDATE OF parent_id, barangay_id
  ON public.children
  FOR EACH ROW
  EXECUTE FUNCTION private.validate_child_parent_link();