# Packet Care

**Mobile-Based Child Immunization Notification and Tracking System for Android** with companion web landing page and health station showcase.

Tailored for **Barangay Puyat, Municipality of Carmen, Surigao del Sur, Philippines**.

---

## 🌟 Architecture Overview

This monorepo contains:
1. **Flutter Application** (`lib/`, `android/`, `web/`, `test/`) — one codebase, two platforms:
   - **Mobile app (Android):** for parents to view their children's schedules and reminders.
   - **Web system:** for BHWs, nurses and RHU administrators, with a desktop sidebar layout.
2. **Web Product Showcase & Landing Page** (`src/`, `public/`, `package.json`) — React + Vite landing page deployed on Vercel featuring direct APK downloads and DOH EPI routine timeline.

---

## 📱 Mobile Application (Flutter)

### Key Features
- **Strict Barangay Puyat Scope:** Curated to the 7 official Puroks of Barangay Puyat, Carmen, Surigao del Sur.
- **Four User Roles (Child Immunization Module):**
  - **Parent (Android app)** — view only: the visit-schedule card (At Birth → 5th Visit), dates given, nurse remarks, progress.
  - **BHW (Flutter Web)** — registers the child (card header fields) and initializes the immunization record; read-only on doses.
  - **Nurse (Flutter Web)** — records vaccine administration (vaccine, dose, actual date, remarks); corrections need a reason and go to an audit trail.
  - **RHU Admin (Flutter Web)** — oversight and reporting; read-only on clinical data. No role can delete a child profile or a vaccination entry.
- **DOH EPI Routine Immunization Schedule:** Configurable in `lib/config/immunization_program.dart` — BCG, Hep B (birth); Pentavalent, OPV, PCV (1½, 2½, 3½ mo); IPV (3½ & 9 mo); MMR (9 mo & 1 yr). Validate against current official PH guidelines before deployment.
- **Backend Authorization:** Role rules enforced in the repository (`lib/services/immunization_permissions.dart`) and in Supabase RLS (`supabase/migrations/`).
- **Status Tracking:** Completed, Due, Upcoming, and Overdue defaulter detection.
- **Automated SMS Alerts:** Automated Semaphore SMS reminders to parents for upcoming and overdue vaccines.
- **Real-Time Push Notifications:** Instant alerts for rescheduled dates, immunization drives, and defaulter tracking.
- **Platform-specific sign-in:** parents can sign in on Android; BHWs, nurses and administrators can sign in on Flutter Web. Wrong-platform sign-ins and restored sessions are rejected with guidance to use the correct platform.
- **Session verification:** restoring a signed-in session requires an online Supabase profile/status check at app startup.
- **PDF Clinical Reports:** One-click generation of official FHSIS-compliant child immunization registries and summary reports.

### Tech Stack
- **Framework:** Flutter (Android 8.0+)
- **State Management:** Riverpod 2.6
- **Routing:** GoRouter 15.1
- **Local Database:** SQLite (`sqflite`)
- **Backend & Realtime:** Supabase (PostgreSQL + Row-Level Security)
- **Push Messaging:** Firebase Cloud Messaging
- **SMS Gateway:** Semaphore API
- **Reporting:** `pdf` & `printing`

---

## 🌐 Web Showcase (React + Vite)

### Tech Stack
- **Framework:** React 19 + Vite 6
- **Styling:** Tailwind CSS 3.4
- **Deployment:** Vercel

### Running Locally
```bash
# Web Landing Page
npm install
npm run dev

# Flutter Mobile App (requires Supabase configuration)
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://<project>.supabase.co --dart-define=SUPABASE_ANON_KEY=<anon key>
```

### Builds: Supabase-only runtime
All normal debug, profile, and release builds connect to Supabase only and do not load demo/mock accounts or sample data. If Supabase credentials are omitted, authentication and data queries fail clearly until configured.

```bash
# Production APK
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon key>
```

Name the APK consistently and update the static landing-page download after each release build:

```powershell
Copy-Item build\app\outputs\flutter-apk\app-release.apk PacketCare.apk -Force
Copy-Item PacketCare.apk public\downloads\PacketCare.apk -Force
```

Automated tests (isolated test fixtures only):
```bash
flutter test --dart-define=ENABLE_TEST_FIXTURES=true
```

The BHW child-registration RPC contract test uses a mock Supabase HTTP client:
```bash
flutter test test/register_child_atomicity_test.dart --dart-define=SUPABASE_URL=https://test.supabase.co --dart-define=SUPABASE_ANON_KEY=test-key
```

Apply pending Supabase migrations before deploying the staff web system; child registration depends on the `register_child_with_schedules` RPC.

### Web system (BHWs, nurses, administrators)
The same Flutter app runs in the browser as the staff web system: desktop browsers get a sidebar layout. Parent sign-ins are rejected with instructions to use the Android app; staff sign-ins are rejected in the Android app. The staff web system requires an online Supabase profile/status check at startup.
Parents register in the Android app. BHWs and nurses can register on the web system, but their accounts remain pending until an RHU administrator approves them.

```bash
flutter run -d chrome --dart-define=SUPABASE_URL=https://<project>.supabase.co --dart-define=SUPABASE_ANON_KEY=<anon key>
flutter build web --release \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon key>            # -> build/web
```

### Production verification
Before a panel presentation, run the local release verifier with the real Supabase publishable configuration:

```powershell
.\scripts\verify-production.ps1 `
  -SupabaseUrl "https://<project>.supabase.co" `
  -SupabaseAnonKey "<publishable-or-anon-key>"
```

This verifies the React tests/build, the complete Flutter test suite and analyzer, and creates a production APK. It does not deploy Supabase or deliver live OTP messages.
Host `build/web` as a static site (e.g. the separate `packetcare-health-system` Vercel project). The Flutter web app uses path URLs so Supabase recovery links can open `/reset-password`; its Vercel rewrite serves the Flutter entry point for app routes. Add `https://packetcare-health-system.vercel.app/reset-password` to Supabase Auth's Redirect URLs. On mobile, recovery opens the web request form in the external browser so the PKCE verifier is available when the email link is opened in that same browser. `PASSWORD_RECOVERY_REDIRECT_URL` can override the callback URL for another environment.

### Re-demonstration evidence
- Complete the [BHW form and stakeholder sign-off](docs/bhw-form-and-stakeholder-signoff.md).
- Use the [panel re-demonstration runbook](docs/panel-redemonstration-runbook.md).

### Supabase setup (fresh project)
1. Link the hosted project with `npx supabase link --project-ref <project-ref>`.
2. Push the ordered migrations with `npx supabase db push --linked --yes`.
3. Deploy the Edge Functions and set their secrets:
   ```bash
   supabase functions deploy admin-otp
   supabase functions deploy admin-create-user
   supabase secrets set SEMAPHORE_API_KEY=<key>                 # admin codes by SMS
   supabase secrets set RESEND_API_KEY=<key> OTP_EMAIL_FROM="PacketCare <no-reply@your-domain>"  # by email
   ```
   Or use the repository deployment wrapper after setting `SUPABASE_ACCESS_TOKEN`:
   ```powershell
   .\scripts\deploy-supabase.ps1 -ProjectRef "<project-ref>"
   ```
3. Create the first administrator in the Supabase dashboard (Auth → Add user), then insert its `users` row with `role = 'admin'`, `status = 'active'` and a mobile number or email for sign-in codes.

### Security model
- **Admin sign-in codes:** after the password, administrators confirm a 6-digit code sent by SMS or email (valid 5 minutes, 5 attempts, resend after 30 s). The database grants admin rights only to a session whose code was verified, so skipping the screen gives no access.
- **Accounts:** parents sign up in the Android app; BHWs and nurses can self-register on Flutter Web and stay *pending* until an RHU administrator approves them. Admin accounts can only be created by an existing, verified administrator through the protected server-side workflow. Nobody can change their own role or status.
- **Data rules:** role permissions are enforced in Postgres row-level security as well as in the app (`lib/services/immunization_permissions.dart`).

---

## 📄 License
Developed for academic, public healthcare research, and community evaluation in Barangay Puyat, Carmen, Surigao del Sur.
