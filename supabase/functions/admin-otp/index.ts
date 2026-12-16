// Sends an administrator's one-time sign-in code by SMS (Semaphore) or email
// (Resend). The code is hashed and stored by create_admin_otp_challenge();
// the app verifies it with the verify_admin_otp() RPC.
//
// Secrets (supabase secrets set ...):
//   SEMAPHORE_API_KEY               for SMS
//   RESEND_API_KEY, OTP_EMAIL_FROM  for email, e.g. "PacketCare <no-reply@yourdomain>"
import { corsHeaders, json, requireCaller, serviceClient } from "../_shared/auth.ts";

function sixDigitCode(): string {
  // Rejection sampling gives an unbiased 000000-999999 code.
  const buf = new Uint32Array(1);
  const limit = Math.floor(0xffffffff / 1_000_000) * 1_000_000;
  do crypto.getRandomValues(buf); while (buf[0] >= limit);
  return String(buf[0] % 1_000_000).padStart(6, "0");
}

function maskPhone(p: string): string {
  return p.length <= 4 ? p : "•".repeat(p.length - 4) + p.slice(-4);
}

function maskEmail(e: string): string {
  const [name, domain] = e.split("@");
  return name.slice(0, 1) + "•".repeat(Math.max(name.length - 1, 1)) + "@" + domain;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const caller = await requireCaller(req);
  if (caller instanceof Response) return caller;
  const { profile } = caller;
  if (profile.role !== "admin" || profile.status !== "active") {
    return json({ error: "Only administrators use sign-in codes." }, 403);
  }

  const { channel } = await req.json().catch(() => ({ channel: "" }));
  if (channel !== "sms" && channel !== "email") {
    return json({ error: "Choose SMS or email." }, 400);
  }
  const destination = channel === "sms" ? profile.contact_number : profile.email;
  if (!destination) {
    return json({
      error: channel === "sms"
        ? "No mobile number on this account."
        : "No email address on this account.",
    }, 400);
  }

  const code = sixDigitCode();
  const { data: expiresAt, error } = await serviceClient().rpc(
    "create_admin_otp_challenge",
    { p_user: caller.id, p_session: caller.sessionId, p_channel: channel, p_code: code },
  );
  if (error) return json({ error: error.message }, 429);

  const text = "PacketCare admin sign-in code: " + code +
    ". It expires in 5 minutes. Do not share this code with anyone.";

  let sent = false;
  if (channel === "sms") {
    const key = Deno.env.get("SEMAPHORE_API_KEY");
    if (!key) {
      console.error("admin-otp: SEMAPHORE_API_KEY is not configured");
    } else {
      const res = await fetch("https://api.semaphore.co/api/v4/messages", {
        method: "POST",
        body: new URLSearchParams({ apikey: key, number: destination, message: text }),
      });
      sent = res.ok;
      if (!res.ok) {
        console.error("admin-otp: Semaphore rejected the SMS", res.status);
      }
    }
  } else {
    const key = Deno.env.get("RESEND_API_KEY");
    const configuredFrom = Deno.env.get("OTP_EMAIL_FROM");
    const from = !configuredFrom ||
      configuredFrom.toLowerCase().includes("@gmail.com")
      ? "PacketCare <onboarding@resend.dev>"
      : configuredFrom;
    if (!key || !from) {
      console.error("admin-otp: email delivery secrets are not configured");
    } else {
      const res = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: { Authorization: "Bearer " + key, "Content-Type": "application/json" },
        body: JSON.stringify({
          from,
          to: [destination],
          subject: "Your PacketCare sign-in code",
          text,
        }),
      });
      sent = res.ok;
      if (!res.ok) {
        console.error("admin-otp: Resend rejected the email", res.status);
      }
    }
  }
  if (!sent) {
    return json({ error: "The code could not be sent. Try the other method." }, 502);
  }

  return json({
    destination: channel === "sms" ? maskPhone(destination) : maskEmail(destination),
    expires_at: expiresAt,
  });
});
