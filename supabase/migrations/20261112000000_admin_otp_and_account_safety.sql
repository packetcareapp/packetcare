-- Security: admin one-time-code verification and account safety.
--
-- 1. Administrators must confirm a 6-digit code (sent by SMS or email by the
--    `admin-otp` Edge Function) for each sign-in session. Until they do,
--    get_user_role() gives them NO admin role, so every admin RLS policy
--    stays closed even if the app's verification screen is bypassed.
-- 2. Only an administrator (or the server) can change a user's role or
--    account status — users can no longer promote themselves.

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- ---------------------------------------------------------------------------
-- Tables (no client policies: reachable only through the functions below)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS admin_otp_challenges (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  session_id   TEXT NOT NULL,
  channel      TEXT NOT NULL CHECK (channel IN ('sms', 'email')),
  code_hash    TEXT NOT NULL,
  attempts     INT  NOT NULL DEFAULT 0,
  expires_at   TIMESTAMPTZ NOT NULL,
  consumed_at  TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS admin_otp_challenges_user_idx
  ON admin_otp_challenges (user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS admin_verified_sessions (
  session_id  TEXT PRIMARY KEY,
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  verified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at  TIMESTAMPTZ NOT NULL
);

ALTER TABLE admin_otp_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE admin_verified_sessions ENABLE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------------------
-- Session helpers
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION current_session_id()
RETURNS TEXT AS $$
  SELECT nullif(auth.jwt() ->> 'session_id', '');
$$ LANGUAGE sql STABLE;

CREATE OR REPLACE FUNCTION admin_session_verified()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM admin_verified_sessions
    WHERE session_id = current_session_id()
      AND user_id = auth.uid()
      AND expires_at > NOW()
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public;

-- Admin rights only after this session's code is verified.
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS user_role AS $$
  SELECT CASE
           WHEN u.role = 'admin' AND NOT admin_session_verified() THEN NULL
           ELSE u.role
         END
  FROM users u
  WHERE u.id = auth.uid() AND u.status = 'active';
$$ LANGUAGE sql SECURITY DEFINER STABLE SET search_path = public;

-- ---------------------------------------------------------------------------
-- Code issue (server only) and verification (signed-in admin)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION create_admin_otp_challenge(
  p_user UUID,
  p_session TEXT,
  p_channel TEXT,
  p_code TEXT
) RETURNS TIMESTAMPTZ AS $$
DECLARE
  expires TIMESTAMPTZ := NOW() + INTERVAL '5 minutes';
BEGIN
  IF p_code !~ '^[0-9]{6}$' THEN
    RAISE EXCEPTION 'Invalid code format';
  END IF;
  IF EXISTS (
    SELECT 1 FROM admin_otp_challenges
    WHERE user_id = p_user AND created_at > NOW() - INTERVAL '30 seconds'
  ) THEN
    RAISE EXCEPTION 'Please wait 30 seconds before requesting another code.';
  END IF;
  IF (SELECT count(*) FROM admin_otp_challenges
      WHERE user_id = p_user AND created_at > NOW() - INTERVAL '1 hour') >= 5 THEN
    RAISE EXCEPTION 'Too many codes requested. Try again in an hour.';
  END IF;

  -- Only the newest code is valid.
  UPDATE admin_otp_challenges SET consumed_at = NOW()
  WHERE user_id = p_user AND consumed_at IS NULL;

  INSERT INTO admin_otp_challenges (user_id, session_id, channel, code_hash, expires_at)
  VALUES (p_user, p_session, p_channel,
          extensions.crypt(p_code, extensions.gen_salt('bf')), expires);
  RETURN expires;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

REVOKE ALL ON FUNCTION create_admin_otp_challenge(UUID, TEXT, TEXT, TEXT)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION create_admin_otp_challenge(UUID, TEXT, TEXT, TEXT)
  TO service_role;

-- Returns TRUE when verified, FALSE for a wrong code (attempt is counted).
CREATE OR REPLACE FUNCTION verify_admin_otp(p_code TEXT)
RETURNS BOOLEAN AS $$
DECLARE
  sid TEXT := current_session_id();
  c admin_otp_challenges;
BEGIN
  IF auth.uid() IS NULL OR sid IS NULL THEN
    RAISE EXCEPTION 'You are not signed in.';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin' AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Only administrators use sign-in codes.';
  END IF;

  SELECT * INTO c FROM admin_otp_challenges
  WHERE user_id = auth.uid() AND session_id = sid AND consumed_at IS NULL
  ORDER BY created_at DESC LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No active code. Request a new code.';
  END IF;
  IF c.expires_at < NOW() THEN
    RAISE EXCEPTION 'This code has expired. Request a new code.';
  END IF;
  IF c.attempts >= 5 THEN
    RAISE EXCEPTION 'Too many incorrect attempts. Request a new code.';
  END IF;

  IF p_code IS NULL OR extensions.crypt(p_code, c.code_hash) <> c.code_hash THEN
    UPDATE admin_otp_challenges SET attempts = attempts + 1 WHERE id = c.id;
    RETURN FALSE;
  END IF;

  UPDATE admin_otp_challenges SET consumed_at = NOW() WHERE id = c.id;
  INSERT INTO admin_verified_sessions (session_id, user_id, expires_at)
  VALUES (sid, auth.uid(), NOW() + INTERVAL '12 hours')
  ON CONFLICT (session_id) DO UPDATE
    SET user_id = EXCLUDED.user_id,
        verified_at = NOW(),
        expires_at = EXCLUDED.expires_at;
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

REVOKE ALL ON FUNCTION verify_admin_otp(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION verify_admin_otp(TEXT) TO authenticated;
REVOKE ALL ON FUNCTION admin_session_verified() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION admin_session_verified() TO authenticated;

-- ---------------------------------------------------------------------------
-- Users cannot change their own role or status
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION protect_user_privileges()
RETURNS TRIGGER AS $$
BEGIN
  IF (NEW.role IS DISTINCT FROM OLD.role OR NEW.status IS DISTINCT FROM OLD.status)
     AND current_user NOT IN ('postgres', 'service_role', 'supabase_admin')
     AND get_user_role() IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Only an administrator can change a role or account status.';
  END IF;
  IF NEW.id <> OLD.id THEN
    RAISE EXCEPTION 'A user id cannot change.';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS users_protect_privileges ON users;
CREATE TRIGGER users_protect_privileges
  BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION protect_user_privileges();
