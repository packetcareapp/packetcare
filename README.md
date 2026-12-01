# Packet Care

**Mobile-Based Child Immunization Notification and Tracking System for Android** with companion web landing page and health station showcase.

Tailored for **Barangay Puyat, Municipality of Carmen, Surigao del Sur, Philippines**.

---

## 🌟 Architecture Overview

This monorepo contains:
1. **Flutter Application** (`lib/`, `android/`, `web/`, `test/`) — one codebase, two platforms:
   - **Mobile app (Android):** primarily for parents (children's schedules, reminders); BHWs can also use it offline in the field.
   - **Web system:** for BHWs, nurses and RHU administrators, with a desktop sidebar layout.
2. **Web Product Showcase & Landing Page** (`src/`, `public/`, `package.json`) — React + Vite landing page deployed on Vercel featuring direct APK downloads and DOH EPI routine timeline.

---

## 📱 Mobile Application (Flutter)

### Key Features
- **Strict Barangay Puyat Scope:** Curated to the 7 official Puroks of Barangay Puyat, Carmen, Surigao del Sur.
- **Four User Roles (Child Immunization Module):**
  - **Parent** — view only: the visit-schedule card (At Birth → 5th Visit), dates given, nurse remarks, progress.
  - **BHW** — registers the child (card header fields) and initializes the immunization record; read-only on doses.
  - **Nurse** — records vaccine administration (vaccine, dose, actual date, remarks); corrections need a reason and go to an audit trail.
  - **RHU Admin** — oversight and reporting; read-only on clinical data. No role can delete a child profile or a vaccination entry.
- **DOH EPI Routine Immunization Schedule:** Configurable in `lib/config/immunization_program.dart` — BCG, Hep B (birth); Pentavalent, OPV, PCV (1½, 2½, 3½ mo); IPV (3½ & 9 mo); MMR (9 mo & 1 yr). Validate against current official PH guidelines before deployment.
- **Backend Authorization:** Role rules enforced in the repository (`lib/services/immunization_permissions.dart`) and in Supabase RLS (`supabase/migrations/`).
- **Status Tracking:** Completed, Due, Upcoming, and Overdue defaulter detection.
- **Automated SMS Alerts:** Automated Semaphore SMS reminders to parents for upcoming and overdue vaccines.
- **Real-Time Push Notifications:** Instant alerts for rescheduled dates, immunization drives, and defaulter tracking.
- **Offline-First Resilience:** Local SQLite storage with auto-synchronization to Supabase when connectivity is restored.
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

# Flutter Mobile App (debug = demo build with sample data)
flutter pub get
flutter run
```

### Builds: production vs. demo
A **release build is production by default**: no sample data or demo accounts. It signs in against Supabase only and does not fall back to mock authentication when Supabase credentials are missing; sign-in reports that the server is not configured. Sample data is enabled only by explicitly setting `USE_MOCK_DATA=true` for a rehearsal build.

```bash
# Production APK
flutter build apk --release   --dart-define=SUPABASE_URL=https://<project>.supabase.co   --dart-define=SUPABASE_ANON_KEY=<anon key>

# Rehearsal / panel-demo APK (sample data; accounts must still be typed in)
flutter build apk --release --dart-define=USE_MOCK_DATA=true
```

### Web system (BHWs, nurses, administrators)
The same Flutter app runs in the browser as the staff web system: desktop browsers get a sidebar layout, and parents who sign in on the web are directed to the mobile app. The web system works online only (the offline sync queue is a mobile feature).

```bash
flutter run -d chrome                                   # develop
flutter build web --release   --dart-define=SUPABASE_URL=https://<project>.supabase.co   --dart-define=SUPABASE_ANON_KEY=<anon key>            # -> build/web
```

### Production verification
Before a panel presentation, run the local release verifier with the real Supabase publishable configuration:

```powershell
.\scripts\verify-production.ps1 `
  -SupabaseUrl "https://<project>.supabase.co" `
  -SupabaseAnonKey "<publishable-or-anon-key>"
```

This verifies the React tests/build, the complete Flutter test suite and analyzer, and creates a production APK. It does not deploy Supabase or deliver live OTP messages.
Host `build/web` as a static site (e.g. a separate Vercel project from the landing page). Routes use `#/` URLs, so no rewrite rules are needed.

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
- **Accounts:** parents sign up directly; self-registered BHWs stay *pending* until an admin approves them; nurse and admin accounts are created only by an admin (server-side). Nobody can change their own role or status.
- **Data rules:** role permissions are enforced in Postgres row-level security as well as in the app (`lib/services/immunization_permissions.dart`).

---

## 📄 License
Developed for academic, public healthcare research, and community evaluation in Barangay Puyat, Carmen, Surigao del Sur.
