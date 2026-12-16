# PacketCare Production Release Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make PacketCare technically deployable as a secured Android application and Flutter staff web system, with live Supabase persistence for every production screen and no provider secret in a client artifact.

**Architecture:** The Flutter clients keep only the Supabase URL and publishable key and fail closed when production configuration is invalid. Supabase owns role-protected persistence, trusted notification creation, and SMS delivery through an Edge Function. Android packaging validates Firebase and signing inputs before release, while a CI/release runbook provides repeatable build and operator checks.

**Tech Stack:** Flutter/Dart, Android Gradle/Kotlin DSL, Supabase Postgres/RLS/Edge Functions, Deno, pgTAP, React/Vite, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-11-30-production-release-design.md`

## Global Constraints

- Keep all service-role, SMS, email, Firebase service-account, keystore, and deployment-token values outside Git and outside Flutter Dart defines.
- Production Flutter builds require a valid HTTPS `SUPABASE_URL`, a non-placeholder `SUPABASE_ANON_KEY`, and `USE_MOCK_DATA` absent or false.
- Parent accounts remain mobile-only; staff web access remains BHW, Nurse, and verified RHU Admin only.
- Preserve the existing clinical permissions, audit trail, and no-delete policy for child and vaccination records.
- Use a Supabase CLI-generated timestamped migration; do not invent its filename or modify applied migrations.
- Pin `SECURITY DEFINER` search paths, revoke default public execution, and test every new authorization boundary with pgTAP.
- Do not report legal, clinical, accessibility, or privacy certification from code checks alone.

## Review Focus

- Missing, non-HTTPS, placeholder, or demo production configuration must render a safe error screen rather than a partially working app (Task 1 test).
- An unauthorized user or a BHW from another barangay must not read/update a request, mark another user's notification, or dispatch an SMS (Tasks 2 and 4 tests).
- Concurrent request submissions must yield distinct references; client calls may not forge resident, child, status, or notification fields (Task 2 test).
- A repeated or indeterminate SMS attempt must remain blocked for 24 hours, while the app reports the server response without leaking recipient details (Task 4 test).
- Android release builds must reject debug signing or a missing Firebase file, but normal Flutter test and web builds must remain runnable without private artifacts (Task 5 test).

---

### Task 1: Fail Closed on Invalid Production Client Configuration

**Files:**
- Create: `lib/screens/auth/production_configuration_error_screen.dart`
- Modify: `lib/config/app_config.dart`
- Modify: `lib/main.dart`
- Modify: `test/app_config_test.dart`
- Create: `test/production_configuration_error_screen_test.dart`

**Interfaces:**
- Produces: `AppConfig.productionReadinessIssues(...) -> List<String>` that flags malformed URLs, placeholders, missing keys, and an explicit demo build.
- Produces: `ProductionConfigurationErrorScreen({required List<String> issues})`, a non-authenticated error screen with no credentials, secrets, or retry into mock mode.
- Consumes: the existing release-mode and Dart-define configuration supplied by `AppConfig`.

- [ ] **Step 1: Write failing configuration validation tests**

Add table-driven tests that accept `https://project.supabase.co` plus a non-placeholder key and reject a placeholder, blank key, `http://` URL, non-URL, and `USE_MOCK_DATA=true` in release mode.

- [ ] **Step 2: Run the focused configuration tests to verify they fail**

Run: `flutter test test/app_config_test.dart`

Expected: FAIL because URL validation and the new cases do not exist.

- [ ] **Step 3: Implement production configuration validation in `lib/config/app_config.dart`**

Keep `resolveMockDataMode` unchanged for existing demo behavior. Add URL parsing that accepts only an absolute HTTPS URI with a host, and return stable issue labels `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `USE_MOCK_DATA=true`.

- [ ] **Step 4: Write the failing safe-startup widget test**

In `test/production_configuration_error_screen_test.dart`, pump the error screen with `['SUPABASE_URL']`; assert it explains that the production configuration is incomplete and does not render a sign-in field or demo-account copy.

- [ ] **Step 5: Implement `ProductionConfigurationErrorScreen` and select it before app initialization**

In `main.dart`, calculate release issues before Supabase/Firebase initialization. When non-empty, run a `MaterialApp` containing `ProductionConfigurationErrorScreen` and return; do not initialize Supabase, notification services, or mock persistence.

- [ ] **Step 6: Run configuration and startup tests**

Run: `flutter test test/app_config_test.dart test/production_configuration_error_screen_test.dart`

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/config/app_config.dart lib/main.dart lib/screens/auth/production_configuration_error_screen.dart test/app_config_test.dart test/production_configuration_error_screen_test.dart
git commit -m "feat: fail closed on invalid production configuration"
```

### Task 2: Add Live Production Data, Trusted Notifications, and RLS Tests

**Files:**
- Create: `supabase/migrations/<generated>_production_services.sql` (create it with `supabase migration new production_services`)
- Create: `supabase/tests/database/production_services_test.sql`
- Modify: `supabase/schema.sql` only if it is maintained as a mirror of migrations; otherwise document why it is not changed in the migration review

**Interfaces:**
- Produces table `public.service_requests` with server-derived resident and barangay ownership, `public.announcements`, and `public.reminder_deliveries`.
- Produces RPCs `public.mark_notification_read(p_notification uuid)`, `public.submit_service_request(p_type text, p_notes text, p_child_id uuid)`, `public.update_service_request(p_request_id uuid, p_status text, p_staff_notes text, p_rejection_reason text)`, `public.publish_announcement(p_title text, p_content text, p_category text, p_priority text)`, `public.update_announcement(...)`, and `public.delete_announcement(p_announcement_id uuid)`.
- Produces: a post-insert clinical-record trigger that inserts a parent notification from database-derived child/vaccine data.
- Consumes: `get_user_role()`, `can_view_child(uuid)`, active account status, and the existing `notifications`, `children`, `users`, `vaccines`, and schedule tables.

- [ ] **Step 1: Create failing pgTAP authorization and integrity tests**

Create `supabase/tests/database/production_services_test.sql` with transactions that seed separate parent, BHW, nurse, and admin identities; use JWT claims to prove all of the following:

```sql
select throws_ok(
  $$insert into public.notifications (user_id, title, message, notification_type)
    values ('00000000-0000-0000-0000-000000000099', 'forged', 'forged', 'system')$$,
  '.*row-level security.*',
  'clients cannot insert arbitrary notifications'
);
```

Also assert that a parent cannot mark another parent's notification; a BHW cannot update a request outside their barangay; concurrent submissions receive distinct `PC-PUYAT-<year>-<serial>` references; unverified admins cannot publish; and an inserted completed clinical record creates one notification for its child's parent.

- [ ] **Step 2: Run the new database test to verify it fails**

Run: `npx supabase test db supabase/tests/database/production_services_test.sql`

Expected: FAIL because the tables, RPCs, trigger, and RLS policies do not exist.

- [ ] **Step 3: Generate and implement the production-services migration**

Run: `npx supabase migration new production_services`

Implement the generated migration with these fixed rules:

- `service_requests` derives `resident_id`, resident display fields, and `barangay_id` from `auth.uid()` and the server; only submitted requests may be created.
- `submit_service_request` verifies any `p_child_id` belongs to the caller, creates a concurrency-safe unique reference using a database sequence, and inserts the resident's submitted notification.
- `update_service_request` accepts only valid forward request-status transitions, requires an active BHW in the request's barangay, derives the staff name from `users`, and inserts the resident's status notification.
- Published announcements are visible to active users; all announcement mutation goes through OTP-verified-admin RPCs. The author is derived from the caller.
- No direct INSERT or UPDATE policy exists for `notifications`; `mark_notification_read` may change only the caller's notification from `unread` to `read`.
- A clinical-record `AFTER INSERT` trigger creates the vaccine-administered parent notification from record, child, and vaccine rows.
- Every new `SECURITY DEFINER` function has `SET search_path = public, pg_temp`, checks the caller's role itself, is revoked from `PUBLIC`, and is granted only to `authenticated` as needed.

- [ ] **Step 4: Run database tests and lint locally**

Run: `npx supabase test db supabase/tests/database/production_services_test.sql`

Expected: PASS.

Run: `npx supabase db lint --level warning --fail-on warning`

Expected: zero lint findings in the new migration.

- [ ] **Step 5: Review Supabase security and migration state**

Run: `npx supabase migration list --local`

Expected: the generated production-services migration appears after the existing four migrations.

Run the applicable Supabase database advisors against the linked staging project only after the operator provides access; record and resolve warnings before production deployment.

- [ ] **Step 6: Commit**

```bash
git add supabase/migrations supabase/tests/database supabase/schema.sql
git commit -m "feat: persist production requests announcements and notifications"
```

### Task 3: Use Live Repository Paths and Remove Mock-Only Production Controls

**Files:**
- Modify: `lib/services/auth_service.dart`
- Modify: `lib/screens/nurse/nurse_screens.dart`
- Modify: `lib/screens/parent/parent_screens.dart`
- Modify: `lib/screens/bhw/bhw_screens.dart`
- Modify: `lib/screens/admin/admin_screens.dart`
- Modify: `lib/widgets/admin_dialogs.dart`
- Modify: `lib/providers/providers.dart` if providers need invalidation or type changes
- Create: `test/production_repository_test.dart`

**Interfaces:**
- Consumes: the Task 2 RPCs and tables using `Supabase.instance.client.rpc` and conventional table reads.
- Produces: production implementations of `getServiceRequests`, `createServiceRequest`, `updateServiceRequestStatus`, `getAnnouncements`, `createAnnouncement`, `updateAnnouncement`, `deleteAnnouncement`, `markNotificationRead`, and live municipal coverage.
- Produces: `deactivateUser(String userId)` replacing permanent client-side `deleteUser` behavior.

- [ ] **Step 1: Write failing production repository tests**

In `test/production_repository_test.dart`, inject a test repository/client seam and assert that production-mode service requests use `submit_service_request`, status changes use `update_service_request`, notification reads use `mark_notification_read`, and no production operation calls `.from('notifications').insert(...)`.

Add widget coverage that the Admin screen says “Disable account,” invokes `deactivateUser`, and does not expose permanent account deletion; add coverage that the quarterly mock roadmap is absent outside demo mode.

- [ ] **Step 2: Run the focused tests to verify they fail**

Run: `flutter test test/production_repository_test.dart`

Expected: FAIL because the repository has mock-only production branches and direct notification writes.

- [ ] **Step 3: Implement real service-request and announcement repository branches**

Map the Task 2 RPC results through the existing `ServiceRequest.fromJson` and `BarangayAnnouncement.fromJson` factories. Preserve mock-mode behavior for panel rehearsal, but in configured production mode never return an empty list or write `MockData` for a screen the user can reach.

Use table reads only for RLS-approved queries. Remove production calls to generic `createNotification`; clinical records, request functions, and the reminder function own their notification creation.

- [ ] **Step 4: Replace destructive account deletion and fake analytics**

Change the administrator interaction and repository method from deletion to setting an account's status to `disabled`, while retaining admin-only authorization and a clear status label. Calculate municipal/barangay counts, due/overdue counts, and coverage from permitted production child/schedule rows; hide the mock quarterly-roadmap section in production until stakeholder-managed target data exists.

- [ ] **Step 5: Run focused Flutter tests**

Run: `flutter test test/production_repository_test.dart test/security_test.dart test/realtime_and_bhw_dashboard_test.dart`

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/services/auth_service.dart lib/screens lib/widgets/admin_dialogs.dart lib/providers/providers.dart test/production_repository_test.dart
git commit -m "feat: connect production staff workflows to Supabase"
```

### Task 4: Deliver BHW Reminders Server-Side Without Client Secrets

**Files:**
- Create: `supabase/functions/_shared/reminder.ts`
- Create: `supabase/functions/_shared/reminder_test.ts`
- Create: `supabase/functions/send-vaccine-reminder/index.ts`
- Modify: `supabase/functions/_shared/auth.ts`
- Modify: `lib/services/sms_service.dart`
- Modify: `lib/screens/bhw/bhw_screens.dart`
- Modify: `lib/config/app_config.dart`
- Modify: `pubspec.yaml`
- Create: `test/sms_service_test.dart`
- Modify: `.env.example`

**Interfaces:**
- Produces: `formatReminderMessage(vaccineName: string): string`, which contains no child name, phone number, or full clinical history.
- Produces: `send-vaccine-reminder` accepting `{ child_id: string, schedule_id: string }` and returning `{ sent: true }` or an HTTP error with a safe user-facing message.
- Produces: Dart `ReminderDeliveryResult` and `SmsService.sendVaccineReminder({required String childId, required String scheduleId})`.
- Consumes: Task 2 `reminder_deliveries`, `can_view_child`, and server-only `SEMAPHORE_API_KEY`.

- [ ] **Step 1: Write failing Deno and Dart contract tests**

In `reminder_test.ts`, assert the formatter includes the vaccine name but neither a child name nor a phone number. Add tests for the 24-hour cooldown predicate with an immediate retry and a retry after 24 hours.

In `test/sms_service_test.dart`, assert a mock-mode call returns a successful `ReminderDeliveryResult` without a network key, while the production code uses the Edge Function body exactly:

```dart
{'child_id': childId, 'schedule_id': scheduleId}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `deno test supabase/functions/_shared/reminder_test.ts`

Expected: FAIL because the formatter and cooldown helper do not exist.

Run: `flutter test test/sms_service_test.dart`

Expected: FAIL because `SmsService` still sends direct HTTP requests using a Dart define.

- [ ] **Step 3: Implement the trusted reminder Edge Function**

Use `requireCaller` and a caller-scoped Supabase client to prove the active caller can see the requested child before a service-role client loads details. Require BHW role; validate that the schedule belongs to the child and is due/overdue; query `reminder_deliveries` for an attempt within 24 hours; record the attempt without recipient/message PII; then send the generic message through Semaphore with `SEMAPHORE_API_KEY` and insert the parent notification.

Return a generic failure for provider errors and an explicit cooldown message without exposing the recipient's phone number. Add only the small authentication helper changes required by this function; do not loosen CORS or reuse a service-role client for authorization.

- [ ] **Step 4: Refactor Flutter reminder calls and remove client-secret support**

Delete `AppConfig.semaphoreApiKey`, remove `SEMAPHORE_API_KEY` from `.env.example`, and remove the unused `http` dependency. Update BHW single and broadcast reminder actions to pass only child/schedule IDs, display `ReminderDeliveryResult.message`, and stop making their own `createNotification` calls. Preserve local demo success only behind `AppConfig.useMockData`.

- [ ] **Step 5: Run function and Flutter verification**

Run: `deno test supabase/functions/_shared/reminder_test.ts`

Expected: PASS.

Run: `flutter test test/sms_service_test.dart test/push_notification_test.dart test/realtime_and_bhw_dashboard_test.dart`

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add supabase/functions lib/services/sms_service.dart lib/screens/bhw/bhw_screens.dart lib/config/app_config.dart pubspec.yaml pubspec.lock .env.example test/sms_service_test.dart
git commit -m "feat: send vaccine reminders through a secured edge function"
```

### Task 5: Enforce Android Release Signing, Network Access, and Firebase Inputs

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml`
- Modify: `android/settings.gradle.kts`
- Modify: `android/app/build.gradle.kts`
- Modify: `.gitignore`
- Create: `scripts/assert-android-release-config.ps1`
- Create: `test/android_release_configuration_test.mjs`

**Interfaces:**
- Produces: `scripts/assert-android-release-config.ps1 -KeyPropertiesPath <path> -FirebaseConfigPath <path>` which exits non-zero on absent/malformed signing or Firebase inputs.
- Consumes: untracked `android/key.properties`, upload keystore, and `android/app/google-services.json` supplied by the release operator.

- [ ] **Step 1: Write failing Android release-configuration checks**

In `test/android_release_configuration_test.mjs`, read the Gradle and manifest files and assert: main manifest includes `android.permission.INTERNET`; settings declares the Google Services plugin; app Gradle applies it; release signing is loaded from `key.properties`; and no release path uses `signingConfigs.getByName("debug")`.

Run: `node --test test/android_release_configuration_test.mjs`

Expected: FAIL against the current debug-signed configuration.

- [ ] **Step 2: Implement the release-only Android configuration boundary**

Add `INTERNET` to the main manifest. Register/apply `com.google.gms.google-services` at compatible versions. In app Gradle, read `key.properties` and throw a clear `GradleException` for a release task if `storeFile`, `storePassword`, `keyAlias`, `keyPassword`, or `google-services.json` is absent; retain ordinary debug behavior. Replace the release debug signing configuration with the loaded upload key.

Ignore `android/key.properties`, release keystores, and `android/app/google-services.json`; do not create fake versions of them.

- [ ] **Step 3: Implement script-level preflight validation**

Make `assert-android-release-config.ps1` validate paths and required properties without printing any secret value. It must reject a missing file, a missing key property, or a Firebase configuration whose Android package name does not match `applicationId`.

- [ ] **Step 4: Run static and negative preflight checks**

Run: `node --test test/android_release_configuration_test.mjs`

Expected: PASS.

Run: `./scripts/assert-android-release-config.ps1 -KeyPropertiesPath .\\android\\missing.properties -FirebaseConfigPath .\\android\\app\\missing.json`

Expected: FAIL with an actionable missing-input error and no secret output.

- [ ] **Step 5: Run the real signed build after operators supply inputs**

Run: `./scripts/assert-android-release-config.ps1 -KeyPropertiesPath <secure-path> -FirebaseConfigPath <secure-path>`

Expected: PASS.

Run: `flutter build apk --release --dart-define=SUPABASE_URL=<https-url> --dart-define=SUPABASE_ANON_KEY=<publishable-key>`

Expected: a signed release APK; do not upload it in this task.

- [ ] **Step 6: Commit**

```bash
git add android .gitignore scripts/assert-android-release-config.ps1 test/android_release_configuration_test.mjs
git commit -m "build: require real Android signing and Firebase config"
```

### Task 6: Automate Verification and Document the Deployment Runbook

**Files:**
- Modify: `scripts/verify-production.ps1`
- Modify: `scripts/deploy-supabase.ps1`
- Create: `.github/workflows/verify.yml`
- Create: `docs/production-release-runbook.md`
- Modify: `README.md`
- Modify: `docs/release-readiness-checklist.md`

**Interfaces:**
- Produces: `verify-production.ps1` parameters for Supabase public configuration and paths to private Android release inputs; it validates, tests, and builds the landing page, APK, and staff web bundle.
- Produces: a CI workflow that runs non-secret checks on pull requests and a manual, secret-backed release verification job.
- Consumes: Task 2 local Supabase tests, Task 5 preflight script, and the two separate deployed web targets.

- [ ] **Step 1: Write failing script and documentation assertions**

Extend `test/landing-production.test.mjs` or create `test/release_script_test.mjs` to assert that `verify-production.ps1` invokes `flutter build web --release`, the Android preflight script, `flutter test`, `flutter analyze --no-pub`, and does not accept a Semaphore Dart define. Assert the runbook includes staging database tests, a real OTP/SMS smoke test, rollback instructions, and distinct landing/staff-web deployment steps.

- [ ] **Step 2: Run script/documentation tests to verify they fail**

Run: `node --test test/landing-production.test.mjs test/release_script_test.mjs`

Expected: FAIL because the verifier builds only an APK and the runbook does not yet exist.

- [ ] **Step 3: Implement repeatable verification and CI**

Make `verify-production.ps1` call the Task 5 preflight before the signed APK build; build `build/web` with the same public Supabase Dart defines; run frontend tests/build, Flutter tests/analyzer, and local `supabase test db` when Docker is available.

Update the deploy script to discover current CLI flags with `--help`, pin or document the tested Supabase CLI major version, deploy `send-vaccine-reminder` with the existing functions, and require secrets rather than warning past a missing live OTP/reminder configuration.

Create CI with separate jobs for Vite, Flutter, Android static configuration, and local pgTAP tests. A manual release job may consume CI-secret keystore/Firebase files but must never log them or deploy automatically. Document artifact retention, version tagging, Vercel/static-host release and rollback, Supabase migration/Edge Function rollout, monitoring, backups, and the required live smoke tests.

- [ ] **Step 4: Run non-secret verification**

Run: `npm ci`

Run: `npm test`

Run: `npm run build`

Run: `flutter test`

Run: `flutter analyze --no-pub`

Expected: all commands pass before any deployment.

- [ ] **Step 5: Run release verification with operator-supplied inputs**

Run: `./scripts/verify-production.ps1 -SupabaseUrl <https-url> -SupabaseAnonKey <publishable-key> -KeyPropertiesPath <secure-path> -FirebaseConfigPath <secure-path>`

Expected: landing output, signed APK, and Flutter staff web bundle are built; no deployment occurs.

- [ ] **Step 6: Commit**

```bash
git add scripts .github/workflows docs README.md test
git commit -m "docs: add production verification and deployment runbook"
```

## Self-Review

- **Spec coverage:** Tasks 1 and 5 cover runtime configuration, Android release signing, network access, and Firebase preflight. Tasks 2–4 cover the missing production data paths, RLS, trusted notifications, and SMS secret removal. Task 6 covers builds, CI, deployment, operations, and external smoke-test evidence.
- **Step scan:** Each task has an independently runnable failing test, one implementation unit, verification, and commit boundary. Migration timestamps are intentionally CLI-generated per repository workflow.
- **Type consistency:** Flutter repository methods consume the exact Task 2 RPC names. The reminder client and Edge Function use the same `child_id`/`schedule_id` contract. Task 5 preflight parameters are the same parameters Task 6 passes to release verification.
- **Review focus:** Configuration (Task 1), cross-tenant/RLS and concurrent references (Task 2), mock-only behavior (Task 3), reminder duplication/privacy (Task 4), and missing signing/Firebase artifacts (Task 5) each have named tests.
- **Proportion:** The plan defines contracts and release boundaries without prescribing SQL bodies or widget layouts that the tests and interfaces already determine.
