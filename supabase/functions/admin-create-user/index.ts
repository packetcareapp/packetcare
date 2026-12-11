// Lets a verified administrator create staff accounts without
// signing out of their own session. Runs with the service role on the
// server; the app never holds that key.
import {
  callerClient,
  corsHeaders,
  json,
  requireCaller,
  serviceClient,
} from "../_shared/auth.ts";

const PHONE = /^(09\d{9}|\+639\d{9})$/;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const caller = await requireCaller(req);
  if (caller instanceof Response) return caller;
  if (caller.profile.role !== "admin" || caller.profile.status !== "active") {
    return json({ error: "Only administrators can create staff accounts." }, 403);
  }
  // The admin must have completed this session's sign-in code.
  const { data: verified } = await callerClient(caller.authHeader).rpc(
    "admin_session_verified",
  );
  if (verified !== true) {
    return json({ error: "Verify your sign-in code first." }, 403);
  }

  const b = await req.json().catch(() => ({}));
  const role = String(b.role ?? "");
  if (role !== "bhw" && role !== "nurse" && role !== "admin") {
    return json({ error: "Role must be BHW, Nurse, or Admin." }, 400);
  }
  const fullName = String(b.full_name ?? "").trim();
  const email = String(b.email ?? "").trim().toLowerCase();
  const password = String(b.password ?? "");
  const phone = String(b.contact_number ?? "").trim();
  const problems: string[] = [];
  if (!fullName) problems.push("full name");
  if (!EMAIL.test(email)) problems.push("valid email");
  if (password.length < 8) problems.push("password of 8+ characters");
  if (!PHONE.test(phone)) problems.push("valid mobile number");
  if (problems.length) {
    return json({ error: "Missing or invalid: " + problems.join(", ") + "." }, 400);
  }

  const admin = serviceClient();
  const { data: created, error: authError } = await admin.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
  });
  if (authError || !created.user) {
    return json({ error: authError?.message ?? "Could not create the account." }, 400);
  }

  const { data: row, error: rowError } = await admin
    .from("users")
    .insert({
      id: created.user.id,
      full_name: fullName,
      email: email.endsWith("@paketcare.local") ? null : email,
      username: b.username ?? null,
      contact_number: phone,
      role,
      status: "active",
      barangay_id: b.barangay_id ?? null,
      purok_id: b.purok_id ?? null,
    })
    .select()
    .single();
  if (rowError) {
    // Keep auth and profile in sync.
    await admin.auth.admin.deleteUser(created.user.id);
    return json({ error: rowError.message }, 400);
  }
  return json({ user: row });
});
