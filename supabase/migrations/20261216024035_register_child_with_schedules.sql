CREATE OR REPLACE FUNCTION public.register_child_with_schedules(
  p_child JSONB,
  p_schedules JSONB
)
RETURNS TABLE(child_id UUID)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $function$
DECLARE
  registered_child_id UUID;
BEGIN
  IF jsonb_typeof(p_child) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'p_child must be a JSON object'
      USING ERRCODE = '22023';
  END IF;

  IF jsonb_typeof(p_schedules) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'p_schedules must be a JSON array'
      USING ERRCODE = '22023';
  END IF;

  IF jsonb_array_length(p_schedules) = 0 THEN
    RAISE EXCEPTION 'at least one immunization schedule is required'
      USING ERRCODE = '22023';
  END IF;

  registered_child_id := NULLIF(p_child->>'id', '')::UUID;
  IF registered_child_id IS NULL THEN
    RAISE EXCEPTION 'p_child.id is required'
      USING ERRCODE = '22023';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(p_schedules) AS schedule(value)
    WHERE schedule.value->>'child_id' IS DISTINCT FROM p_child->>'id'
  ) THEN
    RAISE EXCEPTION 'all schedules must belong to p_child.id'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.children (
    id,
    parent_id,
    registered_by,
    full_name,
    date_of_birth,
    sex,
    birthplace,
    barangay_id,
    purok_id,
    birth_history,
    guardian_name,
    contact_number,
    address,
    mother_name,
    father_name,
    birth_height_cm,
    birth_weight_kg,
    health_center,
    family_number,
    created_at
  )
  VALUES (
    registered_child_id,
    NULLIF(p_child->>'parent_id', '')::UUID,
    NULLIF(p_child->>'registered_by', '')::UUID,
    p_child->>'full_name',
    (p_child->>'date_of_birth')::DATE,
    p_child->>'sex',
    p_child->>'birthplace',
    p_child->>'barangay_id',
    p_child->>'purok_id',
    p_child->>'birth_history',
    p_child->>'guardian_name',
    p_child->>'contact_number',
    p_child->>'address',
    p_child->>'mother_name',
    p_child->>'father_name',
    NULLIF(p_child->>'birth_height_cm', '')::NUMERIC,
    NULLIF(p_child->>'birth_weight_kg', '')::NUMERIC,
    p_child->>'health_center',
    p_child->>'family_number',
    COALESCE(NULLIF(p_child->>'created_at', '')::TIMESTAMPTZ, NOW())
  );

  INSERT INTO public.immunization_schedules (
    id,
    child_id,
    vaccine_id,
    scheduled_date,
    date_given,
    status,
    remarks
  )
  SELECT
    (schedule.value->>'id')::UUID,
    registered_child_id,
    (schedule.value->>'vaccine_id')::UUID,
    (schedule.value->>'scheduled_date')::DATE,
    NULLIF(schedule.value->>'date_given', '')::DATE,
    COALESCE(
      NULLIF(schedule.value->>'status', '')::public.vaccine_status,
      'upcoming'::public.vaccine_status
    ),
    schedule.value->>'remarks'
  FROM jsonb_array_elements(p_schedules) AS schedule(value);

  RETURN QUERY SELECT registered_child_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.register_child_with_schedules(JSONB, JSONB)
  FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.register_child_with_schedules(JSONB, JSONB)
  TO authenticated;
