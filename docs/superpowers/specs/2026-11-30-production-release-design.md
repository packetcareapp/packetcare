# PacketCare Production Release Design

## Intent

Prepare PacketCare for a real, security-conscious release on Android and as a browser-based staff system. The release must preserve the existing role model: parents use Android; BHWs, nurses, and RHU administrators use the staff web system; BHWs may use Android field workflows. The React landing page remains a separately deployed public site.

The user asked to start without further product discovery. The decisions below are therefore implementation defaults, not claims that external provider accounts, clinical approval, or legal compliance already exist.

## Goals

- Release builds fail closed when the Supabase URL or publishable key is missing, malformed, or a demo build is requested.
- Android release builds have the required network permission, use a real upload keystore supplied outside Git, and never fall back to debug signing.
- The Android Firebase/FCM client integration is wired for a supplied Firebase project and release verification rejects a missing Firebase configuration. Backend-originated FCM delivery is explicitly deferred; Supabase Realtime remains the live in-app delivery channel in this release.
- No SMS provider key is compiled into either the APK or staff web assets. BHW-initiated overdue reminders are authorized and sent by a Supabase Edge Function using server-side secrets.
- Notification storage has explicit RLS policies. Parents can only read and mark their own notifications; server functions create notifications for authorized clinical, request-status, and BHW reminder actions.
- Every screen that is currently mock-only has a real backend implementation or is removed from production navigation. This release implements service requests, announcements, live municipal coverage, and account deactivation; it does not ship a production screen that returns empty mock data.
- Repeatable scripts, CI checks, and operator documentation build the landing page, Android APK, and Flutter web output, then identify the hosting and provider steps that must be completed outside the repository.

## Non-goals

- This work does not create Supabase, Firebase, Semaphore, Resend, Vercel, or Google Play accounts; it must not request or commit any secret.
- It does not claim DOH, Data Privacy Act, penetration-test, accessibility, or clinical approval. These require the responsible organizations and independent review.
- It does not change the immunization schedule or the roles' clinical permissions.
- It does not build iOS or make parent accounts usable in the staff web system.
- It does not make FCM a substitute for the in-app Supabase Realtime feed. A backend FCM sender, token lifecycle, and consent/retention policy require their own reviewed delivery design.

## Technical Design

### Runtime configuration

`AppConfig` remains the single source for compile-time Flutter configuration. Production builds require a valid HTTPS Supabase URL and a non-placeholder publishable key. A production configuration error is rendered as a safe, non-authenticated error screen rather than allowing the app to launch in a partial or mock state. The release verifier passes only public Supabase values as Dart defines.

### Android and Firebase release boundary

The main Android manifest declares `INTERNET`, so it is present in release builds rather than only debug builds. Gradle loads `android/key.properties` only when present and rejects a release build without the configured upload keystore; those files stay untracked. The Google Services Gradle plugin is enabled. Firebase project files are supplied by the release operator and checked by the verification script, but no generated Firebase project data is invented or committed by this work.

### Server-side reminder and notification delivery

The Flutter `SmsService` invokes an authenticated `send-vaccine-reminder` Edge Function using only `child_id` and `schedule_id`; it has no Semaphore API key. The function first queries the child through the caller-scoped client, so the existing `can_view_child` RLS rule enforces the BHW's single assigned `users.barangay_id`. It then uses a service-role client to load the recipient and schedule, sends a generic, privacy-conscious message using `SEMAPHORE_API_KEY`, writes a reminder-delivery audit row, and inserts the corresponding parent notification. It returns a success result suitable for the existing BHW UI. The function avoids accepting phone numbers, child names, overdue counts, or arbitrary message text from the client.

An attempted reminder creates an audit row without the phone number or message body and has a server-enforced 24-hour cooldown per child and vaccine dose. The cooldown applies even if the provider response is indeterminate, avoiding duplicate texts and unexpected cost. Clinical administration, service-request submission/status changes, and reminders each create their own trusted notification from server-derived records; generic client-originated notification insertion and the release-only test-push action are removed.

### Data access controls

A new imperative SQL migration adds the missing `service_requests`, `announcements`, and `reminder_deliveries` data model and enables precise RLS. Parents select only their own notifications and call a narrowly scoped `mark_notification_read` database function; no direct notification insert or update policy is granted. Parents can submit and view their own service requests, BHWs can update requests for children they can view, and only OTP-verified administrators can create, edit, or remove announcements. Live municipal coverage is calculated from production records rather than `LocationData` mock counts. The administrator's destructive “delete user” control becomes account deactivation, preserving clinical and audit history. New privileged database functions have pinned search paths and revoked default public execution. Migration verification includes real authenticated role probes against a disposable or linked test project.

### Build, hosting, and release operations

The repository gains a release runbook, CI workflow, and scripts that validate public configuration, execute frontend and Flutter tests/analyzer, build the landing page, APK, and staff web bundle, and collect artifacts. The runbook specifies separate deployments: Vite landing page and Flutter `build/web` staff app, with only the latter receiving the Supabase public configuration. It includes an explicit post-deploy smoke test for parent Android, BHW web, nurse web, admin OTP, access-denied routes, and an SMS reminder using a non-production test account.

## External Inputs Required Before Deployment

- A real Supabase project reference, publishable key, restricted scoped deployment token, and configured Auth redirect URLs.
- Semaphore SMS API key and credits; optional Resend credentials plus a verified sending domain for admin email OTP.
- A Firebase Android project with the final Android application ID registered and its `google-services.json` made available to the release operator.
- An Android upload keystore, alias, and passwords stored in the CI secret manager.
- Hosting ownership and environment variables for the landing page and staff web system.
- Named data controller, privacy notice/consent wording, incident contact, backup and retention policy, clinical schedule approval, and stakeholder acceptance.

## Acceptance Criteria

1. A release APK cannot be built without valid Supabase values, Firebase Android configuration, and a non-debug signing configuration.
2. A release APK and staff web build contain no mock account path and no Semaphore API key.
3. An authenticated active BHW can send a reminder only for a child in the BHW's permitted barangay; the server derives the recipient and message contents and blocks a repeat attempt for 24 hours.
4. A parent can read and mark only their own notification, while direct client insertion into `notifications` is denied.
5. Service requests, announcements, municipal coverage, and staff account deactivation persist and enforce the production role rules; no production repository method silently returns mock data.
6. The existing unit/widget tests, frontend production test, Flutter analyzer, Android release build, and Flutter web release build pass using supplied public configuration.
7. The release runbook records the external deployment and smoke-test actions, including a real OTP and SMS delivery test.
