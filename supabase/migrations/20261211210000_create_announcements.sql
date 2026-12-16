-- Community announcements for the Barangay Puyat health system.

CREATE TABLE IF NOT EXISTS public.announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'General Notice',
  priority TEXT NOT NULL DEFAULT 'normal'
    CHECK (priority IN ('normal', 'urgent', 'emergency')),
  author_name TEXT NOT NULL,
  is_published BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS announcements_created_at_idx
  ON public.announcements (created_at DESC);

CREATE INDEX IF NOT EXISTS announcements_published_idx
  ON public.announcements (is_published, created_at DESC);

ALTER TABLE public.announcements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS announcements_published_select ON public.announcements;
CREATE POLICY announcements_published_select
  ON public.announcements
  FOR SELECT
  TO anon, authenticated
  USING (is_published = true);

DROP POLICY IF EXISTS announcements_admin_select ON public.announcements;
CREATE POLICY announcements_admin_select
  ON public.announcements
  FOR SELECT
  TO authenticated
  USING (get_user_role() = 'admin');

DROP POLICY IF EXISTS announcements_admin_insert ON public.announcements;
CREATE POLICY announcements_admin_insert
  ON public.announcements
  FOR INSERT
  TO authenticated
  WITH CHECK (get_user_role() = 'admin');

DROP POLICY IF EXISTS announcements_admin_update ON public.announcements;
CREATE POLICY announcements_admin_update
  ON public.announcements
  FOR UPDATE
  TO authenticated
  USING (get_user_role() = 'admin')
  WITH CHECK (get_user_role() = 'admin');

DROP POLICY IF EXISTS announcements_admin_delete ON public.announcements;
CREATE POLICY announcements_admin_delete
  ON public.announcements
  FOR DELETE
  TO authenticated
  USING (get_user_role() = 'admin');

GRANT SELECT ON TABLE public.announcements TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.announcements
  TO authenticated;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.announcements;
EXCEPTION WHEN duplicate_object OR undefined_object THEN NULL;
END $$;
