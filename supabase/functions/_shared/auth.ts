// Shared helpers for PacketCare Edge Functions.
import { createClient, type SupabaseClient } from "jsr:@supabase/supabase-js@2";

export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

/** Service-role client. Never returned to callers. */
export function serviceClient(): SupabaseClient {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false, autoRefreshToken: false } },
  );
}

/** Client acting as the caller (their JWT), so RLS and RPCs see them. */
export function callerClient(authHeader: string): SupabaseClient {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    },
  );
}

function decodeJwtPayload(token: string): Record<string, unknown> {
  const part = token.split(".")[1] ?? "";
  const b64 = part.replace(/-/g, "+").replace(/_/g, "/");
  const padded = b64 + "=".repeat((4 - (b64.length % 4)) % 4);
  return JSON.parse(atob(padded));
}

export interface Caller {
  id: string;
  sessionId: string;
  authHeader: string;
  profile: {
    role: string;
    status: string;
    email: string | null;
    contact_number: string | null;
    full_name: string;
  };
}

/** Verifies the bearer token and loads the caller's profile. */
export async function requireCaller(req: Request): Promise<Caller | Response> {
  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "You are not signed in." }, 401);

  const admin = serviceClient();
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data.user) return json({ error: "You are not signed in." }, 401);

  const sessionId = String(decodeJwtPayload(token).session_id ?? "");
  if (!sessionId) return json({ error: "Invalid session." }, 401);

  const { data: profile } = await admin
    .from("users")
    .select("role, status, email, contact_number, full_name")
    .eq("id", data.user.id)
    .single();
  if (!profile) return json({ error: "Profile not found." }, 403);

  return { id: data.user.id, sessionId, authHeader, profile };
}
