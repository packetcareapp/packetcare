# Notifications and Parent Directory Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace all SMS delivery with persisted in-app and Android FCM notifications, email-only administrator OTP, and a secure BHW parent directory with contact-number editing.

**Architecture:** Supabase remains the source of truth for notifications; new database tables/RPCs enforce recipients and device-token ownership, while Edge Functions deliver FCM and scheduled reminders. Flutter registers device tokens, consumes the existing Realtime notification stream, and invokes server-authorized BHW reminder commands rather than directly inserting another user's notification. The BHW parent directory is based on the existing scoped `parent_directory` view/table and exposes only a narrow contact-number update RPC.

**Tech Stack:** Flutter/Dart, Riverpod, Supabase Postgres/RLS/RPC/Realtime/Edge Functions/Cron, Firebase Cloud Messaging HTTP v1, Resend.

**Spec:** `docs/superpowers/specs/2026-12-16-notifications-without-sms-design.md`

## Global Constraints

- Use `Asia/Manila` for all automated reminder date comparisons and scheduling.
- Parent vaccine reminders go only to the existing `children.parent_id`; staff receive account and system notices only.
- Do not store Firebase service-account credentials, Resend keys, or any replacement secret in the repository.
- Android uses native FCM; web remains notification-centre plus Realtime in-app alerts only.
- SMS, Semaphore configuration, SMS UI/copy, and SMS tests are removed; administrator OTP is email-only.
- A BHW may access only same-barangay parents and may update only `users.contact_number` through a restricted RPC.
- Existing notifications are immutable history; failed push delivery must not remove a persisted notification.
- Reconcile the remote migration history and partial `20261111000100_child_immunization_module.sql` state before applying any migration created by this plan.

## Review Focus

- A notification received through both FCM and Realtime appears as one heads-up alert, tested in Task 4.
- A stale/unregistered FCM token cannot make a persisted notification fail, tested in Task 3.
- Reminder scheduling near midnight uses Manila dates rather than the device/UTC date, tested in Task 3.
- A BHW cannot query or edit a parent outside their barangay, tested in Task 1.
- A completed, rescheduled, or manually retried dose does not create medically incorrect duplicate reminders, tested in Task 3.

---

### Task 0: Reconcile the existing production migration baseline

**Files:**
- Modify: no repository files.
- Inspect: Supabase Dashboard SQL Editor and remote migration history.

**Interfaces:**
- Produces a remote schema whose `supabase_migrations.schema_migrations` entries accurately represent every already-applied migration.
- Blocks Tasks 1, 2, and 6 from applying any new migrations until the prior partial migration is resolved.

- [ ] **Step 1: Inspect the child-immunization migration markers in production**

Run the read-only marker query from the migration-recovery investigation for `children_dob_not_future`, `vaccination_amendments`, `validate_immunization_record`, `can_view_child`, schedule `date_given`, record `voided_at`, and `immunization_schedules_child_vaccine_uniq`.

- [ ] **Step 2: Repair or recover only the verified state**

If all markers are present, run `npx supabase migration repair --remote --status applied 20261111000100`. If any marker is absent, first create and review a narrowly scoped recovery migration for the missing object; do not mark the migration applied until every marker is present.

- [ ] **Step 3: Apply the remaining pre-feature migrations and verify history**

Run: `npx supabase db push --remote --dry-run`

Expected: it lists only unrecorded, not-yet-applied existing migrations. Apply them only after reviewing the list, then run `npx supabase migration list --remote` and confirm local and remote versions match.

### Task 1: Secure notification, token, reminder, and parent-contact database contract

**Files:**
- Create: `supabase/migrations/20261216_notification_delivery_and_parent_directory.sql`
- Create: `supabase/tests/notification_delivery_and_parent_directory.test.sql`
- Modify: `supabase/migrations/20261216034817_parent_directory_and_child_link_scope.sql` only if a compatibility correction is required by the new migration; otherwise leave immutable migration history untouched.

**Interfaces:**
- Produces `public.device_tokens`, `public.notification_deliveries`, and `public.reminder_deduplication` tables with RLS.
- Produces `public.register_device_token(p_token text, p_platform text) returns void`, `public.remove_device_token(p_token text) returns void`, `public.update_parent_contact_number(p_parent_id uuid, p_contact_number text) returns void`, and `public.send_bhw_reminder(p_child_id uuid, p_request_id uuid) returns uuid`.
- Produces a service-only reminder creation entry point that inserts notifications using recipient, schedule, scheduled-date, phase, and Manila ISO-week idempotency dimensions.
- Later tasks consume the RPC names and notification IDs returned by `send_bhw_reminder`.

- [ ] **Step 1: Write failing Supabase SQL tests for token RLS and BHW parent scope**

Test that a signed-in user can register/remove only their token, an active BHW can update a same-barangay parent's contact number, and attempts to update/query another barangay fail.

- [ ] **Step 2: Run the SQL tests to verify they fail**

Run: `npx supabase test db --local --file supabase/tests/notification_delivery_and_parent_directory.test.sql`

Expected: FAIL because the tables and RPCs do not exist.

- [ ] **Step 3: Implement the migration contract**

Create the tables, indexes, RLS policies, grants, publication additions for `notifications`, `children`, `immunization_schedules`, and `immunization_records`, and the four RPCs. `send_bhw_reminder` must validate active BHW role, caller/child barangay, linked active parent, and request-ID idempotency. `update_parent_contact_number` must update no field other than `users.contact_number`; the existing trigger updates `parent_directory`.

- [ ] **Step 4: Add reminder idempotency tests**

Assert that the same pre-due/due run cannot duplicate, a weekly overdue key changes only with Manila ISO week, a new scheduled date permits a new cycle, and completed schedules produce no row.

- [ ] **Step 5: Run the database tests to verify they pass**

Run: `npx supabase test db --local --file supabase/tests/notification_delivery_and_parent_directory.test.sql`

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add supabase/migrations/20261216_notification_delivery_and_parent_directory.sql supabase/tests/notification_delivery_and_parent_directory.test.sql
git commit -m "feat: secure notification delivery and parent directory data"
```

### Task 2: Email-only administrator OTP and SMS removal

**Files:**
- Create: `supabase/migrations/20261216_email_only_admin_otp.sql`
- Modify: `supabase/functions/admin-otp/index.ts`
- Modify: `lib/services/admin_otp_service.dart`
- Modify: `lib/screens/auth/admin_otp_screen.dart`
- Modify: `lib/config/app_config.dart`
- Delete: `lib/services/sms_service.dart`
- Modify: `test/security_test.dart`
- Modify: `test/real_data_auth_test.dart`
- Modify: `test/real_data_repository_test.dart`
- Modify: `README.md`

**Interfaces:**
- Consumes the existing `admin-otp` function endpoint and `create_admin_otp_challenge` RPC.
- Produces `AdminOtpService.requestCode(AppUser admin, {DateTime? now}) -> Future<OtpRequestResult>` with email as the sole destination.
- Produces an `admin-otp` Edge Function that accepts no channel selector and returns `{ destination, expires_at }`.

- [ ] **Step 1: Write failing service and widget tests for email-only OTP**

Assert that an admin without an email receives a clear error, an admin with email sends an `admin-otp` invocation without `channel`, and the OTP screen has no SMS or alternate-method controls.

- [ ] **Step 2: Run focused tests to verify they fail**

Run: `flutter test test/security_test.dart test/real_data_auth_test.dart --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: FAIL because `OtpChannel` and SMS choices still exist.

- [ ] **Step 3: Implement the email-only OTP path**

Change the database validation to `email` only, remove Semaphore code/secrets from the Edge Function, remove `OtpChannel` and phone masking from Dart, and render a single email destination/send flow in the screen. Keep cooldown, attempt limit, expiry, and verified-session behavior unchanged.

- [ ] **Step 4: Remove SMS dependencies and references**

Delete the SMS service, `AppConfig.semaphoreApiKey`, SMS-specific tests, setup documentation, configuration guidance, settings UI, and user-facing SMS copy. Update any imports and test fixtures that reference them.

- [ ] **Step 5: Run focused tests to verify they pass**

Run: `flutter test test/security_test.dart test/real_data_auth_test.dart test/real_data_repository_test.dart --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add supabase/migrations/20261216_email_only_admin_otp.sql supabase/functions/admin-otp/index.ts lib test README.md
git rm lib/services/sms_service.dart
git commit -m "feat: replace SMS OTP and reminders with email and app notifications"
```

### Task 3: Server-side FCM delivery and automated reminders

**Files:**
- Create: `supabase/functions/notification-dispatch/index.ts`
- Create: `supabase/functions/scheduled-reminders/index.ts`
- Modify: `supabase/functions/_shared/auth.ts` only for shared, non-secret helpers needed by both functions.
- Create: `supabase/functions/notification-dispatch/index.test.ts`
- Create: `supabase/functions/scheduled-reminders/index.test.ts`
- Modify: `README.md`

**Interfaces:**
- Consumes `device_tokens`, notification rows, reminder idempotency tables, and `SUPABASE_SERVICE_ROLE_KEY`.
- Produces `POST /functions/v1/notification-dispatch` accepting a trusted `{ notification_id }` request and returning delivery counts.
- Produces scheduled `POST /functions/v1/scheduled-reminders` that creates due parent notifications using Manila time.
- Requires secrets `FIREBASE_SERVICE_ACCOUNT_JSON`, `RESEND_API_KEY`, and `OTP_EMAIL_FROM`; Firebase credentials stay server-side.

- [ ] **Step 1: Write failing Edge Function tests**

For dispatch, assert FCM failures leave the notification row intact and invalid-registration responses deactivate the token. For reminders, assert Manila pre-due/due/weekly-overdue timing, complete-dose exclusion, reschedule versioning, and same-run idempotency.

- [ ] **Step 2: Run the Edge Function tests to verify they fail**

Run: `deno test --allow-env --allow-net supabase/functions/notification-dispatch/index.test.ts supabase/functions/scheduled-reminders/index.test.ts`

Expected: FAIL because the functions do not exist.

- [ ] **Step 3: Implement `notification-dispatch`**

Use Firebase HTTP v1 OAuth derived from `FIREBASE_SERVICE_ACCOUNT_JSON`; fetch only active recipient tokens with the service client; include `notification_id`, `user_id`, `child_id`, type, title, and message in payload; record each attempt without rolling back the notification.

- [ ] **Step 4: Implement `scheduled-reminders`**

Use `Asia/Manila` to choose incomplete parent-linked schedules. Create pre-due, due, and ISO-week overdue notifications through the Task 1 service entry point, then dispatch their IDs. Do not send to unlinked children or staff.

- [ ] **Step 5: Document deployment hooks and schedule**

Document the protected invocation/webhook or queue trigger used to dispatch every persisted notification, the daily scheduled invocation, and exact secret names. Include the Supabase CLI commands without values.

- [ ] **Step 6: Run tests to verify they pass**

Run: `deno test --allow-env --allow-net supabase/functions/notification-dispatch/index.test.ts supabase/functions/scheduled-reminders/index.test.ts`

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add supabase/functions README.md
git commit -m "feat: deliver FCM notifications and schedule parent reminders"
```

### Task 4: Flutter device registration and single-delivery notification UX

**Files:**
- Modify: `lib/services/notification_service.dart`
- Modify: `lib/services/auth_service.dart`
- Modify: `lib/providers/providers.dart`
- Modify: `lib/main.dart`
- Modify: `lib/widgets/realtime_notification_overlay.dart`
- Modify: `test/push_notification_test.dart`
- Modify: `test/realtime_and_bhw_dashboard_test.dart`

**Interfaces:**
- Consumes `register_device_token` and `remove_device_token` RPCs from Task 1.
- Produces `NotificationService.subscribeToUser(String userId)` that registers/refreshes the current FCM token, subscribes to user Realtime inserts, and tracks notification IDs already dispatched.
- Produces `NotificationService.unsubscribe()` that detaches Realtime and removes the current token association.

- [ ] **Step 1: Write failing tests for device registration and notification deduplication**

Assert sign-in registration uses the RPC with Android platform, Firebase token rotation re-registers, sign-out removes the token, and a shared notification ID from FCM and Realtime emits one overlay event.

- [ ] **Step 2: Run focused tests to verify they fail**

Run: `flutter test test/push_notification_test.dart test/realtime_and_bhw_dashboard_test.dart --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: FAIL because topic subscriptions and duplicate dispatch remain.

- [ ] **Step 3: Replace user-ID topics with token registration**

Remove `subscribeToTopic('user_$userId')`; persist the FCM token through Task 1 RPCs, subscribe to `onTokenRefresh`, process `getInitialMessage`, and preserve the existing in-app Realtime subscription and navigation callback.

- [ ] **Step 4: Implement duplicate suppression and provider refresh**

Keep a bounded recently-dispatched notification-ID set so FCM plus Realtime does not show two heads-up banners, while `notificationsProvider` is invalidated on each database change.

- [ ] **Step 5: Run focused tests to verify they pass**

Run: `flutter test test/push_notification_test.dart test/realtime_and_bhw_dashboard_test.dart --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/services/notification_service.dart lib/services/auth_service.dart lib/providers/providers.dart lib/main.dart lib/widgets/realtime_notification_overlay.dart test
git commit -m "feat: register FCM devices and deduplicate live alerts"
```

### Task 5: BHW notification commands and parent directory screens

**Files:**
- Modify: `lib/services/auth_service.dart`
- Modify: `lib/providers/providers.dart`
- Modify: `lib/screens/bhw/bhw_screens.dart`
- Modify: `lib/router/app_router.dart`
- Modify: `lib/widgets/layout_widgets.dart` if the BHW shell needs a Parents navigation item.
- Create: `test/bhw_parent_directory_test.dart`
- Modify: `test/bhw_registration_flow_test.dart`

**Interfaces:**
- Consumes `send_bhw_reminder`, `update_parent_contact_number`, and parent-directory RLS from Task 1.
- Produces `DataRepository.sendBhwReminder({required String childId, required String requestId}) -> Future<AppNotification>` and `DataRepository.updateParentContactNumber({required String parentId, required String contactNumber}) -> Future<void>`.
- Produces `/bhw/parents` and `/bhw/parent/:id` routes.

- [ ] **Step 1: Write failing repository and widget tests**

Assert an individual BHW action invokes `send_bhw_reminder` rather than SMS/direct cross-user insert; a broadcast confirms exact eligible child count and sends distinct request IDs; the directory filters/searches same-barangay parents, opens linked children, and saves only contact number.

- [ ] **Step 2: Run the focused tests to verify they fail**

Run: `flutter test test/bhw_parent_directory_test.dart test/bhw_registration_flow_test.dart --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: FAIL because BHW screens still expose SMS actions and have no parent directory route.

- [ ] **Step 3: Implement repository commands**

Map BHW reminder RPC data to `AppNotification`; generate a UUID request ID per user action; add the scoped parent directory child lookup and contact-number RPC methods. Invalidate parent, child, and notification providers after successful mutation.

- [ ] **Step 4: Replace the defaulter SMS UI and add parent screens**

Rename actions to `Notify parent` and `Send reminders`, remove contact-number eligibility gates and SMS failure copy, use the server command, show partial failure results, and add a BHW Parent Directory/profile with linked child cards and a contact-number edit dialog.

- [ ] **Step 5: Run focused tests to verify they pass**

Run: `flutter test test/bhw_parent_directory_test.dart test/bhw_registration_flow_test.dart --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib/services/auth_service.dart lib/providers/providers.dart lib/screens/bhw/bhw_screens.dart lib/router/app_router.dart lib/widgets test
git commit -m "feat: add BHW parent directory and app reminder actions"
```

### Task 6: Full verification and production rollout checklist

**Files:**
- Modify: `README.md`
- Modify: `docs/superpowers/specs/2026-12-16-notifications-without-sms-design.md` only to record any deliberately changed deployment decision.

**Interfaces:**
- Consumes all earlier tasks and deployment configuration.
- Produces a reproducible verification and rollout checklist for the remote Supabase project.

- [ ] **Step 1: Run Flutter static analysis and all tests**

Run: `flutter analyze`

Run: `flutter test --dart-define=ENABLE_TEST_FIXTURES=true`

Expected: both PASS.

- [ ] **Step 2: Validate the Supabase migration sequence before remote application**

Run: `npx supabase db push --remote --dry-run`

Expected: only the newly created notification/email-OTP migrations are listed.

- [ ] **Step 3: Document and manually verify production prerequisites**

Record the FCM service-account secret setup, Resend setup, Edge Function deployment, daily scheduler configuration, notification permission behavior, foreground/background/terminated Android handling, and same-barangay BHW authorization checks.

- [ ] **Step 4: Commit**

```bash
git add README.md docs/superpowers
git commit -m "docs: add notification rollout verification"
```
