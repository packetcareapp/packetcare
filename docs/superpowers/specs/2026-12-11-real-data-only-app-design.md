# PacketCare Real-Data-Only App Design

## Intent

Make the Flutter Android app and Flutter staff web system use the configured
PacketCare Supabase project as their only runtime source of account and
health-record data. The user wants demo/mock content removed and wants the
updated app installed on their phone.

## Goals

- Normal debug, profile, and release app builds do not default to demo/mock
  accounts or records.
- Login, OTP, registration, and data repositories never silently switch to
  in-memory sample records when Supabase is missing or a request fails.
- Missing Supabase configuration and backend errors are surfaced clearly.
- Empty Supabase query results render as empty states; they do not generate or
  seed fictional people, children, vaccinations, notifications, or reports.
- Remove demo-only login hints and demo OTP display from the shipped app.
- Keep synthetic fixtures isolated to automated tests, not normal app/web
  runtime behavior.
- Build the Flutter web output and a configured Android APK using only the
  public Supabase URL and publishable key supplied at build time.
- Do not insert, update, or delete production Supabase records as part of this
  code change.

## Non-goals

- Do not create real Auth users or assign production user roles.
- Do not seed fictional or real clinical data.
- Do not change Supabase schema, RLS, clinical workflows, or role permissions.
- Do not update the separate React landing page.
- Do not replace existing user changes to `.gitignore`,
  `public/downloads/packetcare.apk`, or `src/data/config.js`.
- Do not publish a production Vercel deployment without explicit approval.

## Technical Design

### Runtime data source

Remove the implicit debug-build mock default. Ordinary app builds use Supabase
and fail clearly when it is not configured. Any fixtures needed by tests are
provided by test-only setup and are never enabled by a normal `flutter run`,
APK, or Flutter web build. Remove app-facing mock authentication, sample
accounts, demo OTP display, mock repositories, and silent sample-data
fallbacks. A real request failure remains an error; an empty successful
response remains empty.

Keep fixed Barangay Puyat location identifiers only where they are required
for supported scope and foreign-key references. They are configuration, not
sample patient records; screens must still load actual selectable location
records from Supabase where the existing workflow requires it.

### Verification

Add focused coverage proving default builds do not enable mock mode, failed
configuration does not trigger a mock fallback, and empty backend results stay
empty. Run the relevant Flutter tests and analyzer, then build Flutter web and
the Android APK with the configured Supabase public values. Do not include
service-role keys or other server secrets in client builds.

### Delivery and device installation

Build the Android APK to Flutter's normal output directory without replacing
the currently modified public APK. Install it only if the user's Android phone
is visible to the available device tooling. Current discovery found no Android
device and no `adb` executable, so direct installation is currently blocked;
if that remains true, provide the completed APK and concise USB-debugging or
manual-install steps.

Build the Flutter web bundle for the staff system, not the React landing page.
Use a Vercel preview deployment for verification; production promotion is
outside scope unless separately approved.

## Acceptance Criteria

1. A normal debug run, Flutter web build, and APK build do not show mock
   accounts, mock data, or demo OTP.
2. No normal runtime path falls back from an absent/failed Supabase request to
   canned records.
3. Empty Supabase collections render without invented records.
4. Automated tests use isolated fixtures and pass without re-enabling mock
   behavior for ordinary app builds.
5. Flutter analysis and targeted tests pass; Flutter web and Android builds
   complete with the supplied public Supabase configuration.
6. The existing user-modified files remain untouched.
7. Installation is reported as complete only if the actual phone is detected
   and the install command succeeds; otherwise, the APK is delivered with the
   device limitation stated clearly.
