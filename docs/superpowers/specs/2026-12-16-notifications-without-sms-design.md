# Notifications without SMS — design

## Intent

PacketCare will stop using SMS altogether. Parents receive vaccination reminders in the app and, on Android, as Firebase Cloud Messaging (FCM) push notifications. BHWs, nurses, and administrators receive only account and system notices. Administrator sign-in codes are delivered by email only.

## Goals

- Keep every user-facing notification in the existing `notifications` table so it is visible in the notification centre and can be marked read.
- Show a realtime in-app banner when the app is open.
- Deliver a native Android notification via FCM when the parent app is backgrounded or closed.
- Let a BHW send an individual or broadcast vaccine reminder to the linked parents within the BHW's barangay.
- Generate parent reminder notifications automatically: three days before a scheduled dose, on its due date, and weekly while overdue. Each event/dose/recipient combination is deduplicated.
- Restrict vaccine reminders to the linked parent. Staff get only account-approval, account-status, and system notifications.
- Give BHWs a parent directory limited to their assigned barangay, with each parent's linked children and immunization status.
- Allow a BHW to update only a same-barangay parent's mobile contact number for care coordination.
- Make administrator verification email-only.
- Remove Semaphore, SMS actions, SMS settings, SMS copy, secrets, and SMS tests.

## Non-goals

- No web-browser native push notifications in this change; web users retain the notification centre and realtime in-app banners.
- No SMS fallback when a device declines notification permission or has no FCM token.
- No broadening of parent, BHW, nurse, or administrator data access beyond the explicitly scoped BHW parent directory and contact-number update.
- BHWs cannot edit a parent's name, email, role, account status, authentication data, or barangay through the parent directory.

## Product flow

1. On Android sign-in, the app requests notification permission, obtains the FCM registration token, and upserts it for the signed-in user. Sign-out removes that device token association.
2. When the app is open, a notification inserted for the current user arrives through Supabase Realtime, refreshes the notification centre, and shows the existing heads-up overlay once.
3. A database trigger or scheduled Edge Function creates a persistent `notifications` row for eligible parent reminders. A database webhook/Edge Function sends FCM to that user's active device tokens using the same notification ID and child ID as payload.
4. Tapping a native notification opens the child's detail page; a general/system notification opens the notification centre. The app handles both a foreground tap and an app launched from a notification.
5. The BHW defaulter screen replaces `SMS` / `Broadcast SMS` with `Notify parent` / `Send reminders`. It creates the same persisted notifications and invokes the secure delivery path; it never reads or sends a phone number.
6. Administrator OTP UI has no channel picker. It sends the code to the administrator email and shows the masked email address.
7. The BHW Parent Directory lists only parents in the BHW's barangay. Selecting a parent shows their linked children, each child's vaccination status and next due dose, and allows navigation into the existing child detail.
8. From that parent profile, a BHW may correct the parent's mobile contact number. The save action uses a restricted backend RPC rather than granting BHWs general access to the `users` table.

## Data and backend

- Add `public.device_tokens`: token primary key, `user_id`, platform, timestamps, and optional `last_seen_at`. Enable RLS so clients can manage only their own tokens; service-side code can read all tokens for delivery.
- Add a notification delivery function that is callable only by trusted server-side code. It accepts a notification ID, fetches the notification and active tokens, and sends FCM HTTP v1 messages using Firebase service-account credentials stored solely as Supabase secrets.
- Add a database trigger/webhook after notification insert to invoke the delivery function. FCM failures do not roll back the database notification; stale/unregistered tokens are deleted or disabled.
- Add a scheduled reminder function. It creates idempotent records using a new notification-deduplication key/table, so retries and daily runs cannot duplicate a reminder.
- Add all shared data tables needed for realtime (`children`, `immunization_schedules`, `immunization_records`, and `notifications`) to the `supabase_realtime` publication. The existing RLS policies remain the visibility gate.
- Use the existing `parent_directory` as the BHW list source, but add a restricted `update_parent_contact_number` RPC. It verifies that the caller is an active BHW, the target is an active parent, and both belong to the same barangay; it updates only `users.contact_number`. The existing trigger keeps `parent_directory` synchronized.
- The parent detail loads linked children through the existing child RLS scope; no parent account fields beyond directory fields are exposed.
- Change the admin OTP database constraint/API to accept only the `email` channel. Simplify the `admin-otp` Edge Function to send through Resend only, removing Semaphore references and secrets.

## Client changes

- Replace topic-based FCM subscription with per-device-token registration. User-ID topics are guessable and do not enforce the database/RLS recipient rules.
- Persist FCM tokens with the backend, refresh them when Firebase rotates a token, and remove them at sign-out.
- Keep the notification overlay and notification centre, but prevent duplicate heads-up alerts when the same notification arrives from both Realtime and FCM.
- Update BHW reminder actions and all copy to notifications/push; remove the SMS service and `AppConfig` Semaphore configuration.
- Update auth/profile/help/admin-settings text and screens to remove SMS references and email-only OTP wording.
- Add BHW Parent Directory list/detail/edit-contact screens and routes, using the restricted contact RPC and existing child-detail route.

## Required deployment configuration

- Firebase Android configuration remains required for the app.
- Configure a Firebase service account for FCM HTTP v1 as Supabase Edge Function secrets; never commit it.
- Configure Resend `RESEND_API_KEY` and `OTP_EMAIL_FROM` for administrator OTP email.
- Schedule the reminder Edge Function daily through Supabase Cron/Scheduled Functions.
- Apply the new Supabase migration(s), deploy Edge Functions, and set secrets before releasing the app build.

## Verification

- Unit tests cover notification serialization, token registration/refresh/removal, one-time in-app dispatch, and email-only OTP validation.
- Repository and widget tests cover individual and broadcast parent notifications without an SMS dependency.
- Database tests cover RLS token ownership, notification deduplication, recipient scope, and reminder timing.
- Manual Android test: foreground, background, terminated-app, notification tap, permission denied, and stale-token paths.
- Manual role test: parent receives only their linked child's reminder; staff do not receive vaccine reminders; administrator code is delivered only by email.

## Builder decisions

- The scheduled reminders are sent three days before, on the due date, and weekly thereafter while overdue. This is a reasonable default selected for this implementation.
- `Asia/Manila` is the canonical reminder timezone. The daily scheduler and all reminder-date comparisons use this timezone, not the device timezone.
- An automatic reminder's idempotency key includes the recipient, schedule row, scheduled-date version, reminder phase (`pre_due`, `due`, or `overdue`), and, for overdue reminders, the ISO week in Manila time. Rescheduling changes the scheduled-date version, allowing fresh relevant reminders; retrying the same run cannot duplicate one.
- Only an incomplete schedule (`upcoming`, `due`, or `overdue`, with no `date_given`) is reminder-eligible. The scheduler always uses its current scheduled date. Completed doses receive no further reminders.
- A child has one canonical notification recipient: its existing `children.parent_id`. The app does not introduce multiple-parent delivery in this change.
- Notifications are immutable history. A reschedule or recorded dose does not retract an earlier reminder; the next scheduled run uses the updated row and does not send an obsolete repeat. A separate update notification may be created by the staff action that changes a schedule.
- Individual and broadcast BHW reminder actions remain available, but delivery is notification/push only.
- A BHW broadcast targets every currently eligible defaulter in the BHW's active barangay and current screen filters. The confirmation dialog states the exact count before delivery.
- A manual BHW send is a distinct, idempotent action keyed by a client request ID. It is not blocked by an automatic reminder. Broadcast sends one notification per eligible child, summarising that child's incomplete overdue doses, so the confirmation count is the number of child reminders and the notification opens the correct child record.
- Every persisted notification is sent as Android FCM push to its recipient, including parent vaccine reminders and staff account/system notifications. Web remains in-app only.
- “Contact details” means the parent's mobile contact number only. Editing names, email, location, role, account status, and credentials is deliberately outside this change.
- A failed FCM send is non-fatal because the persisted in-app notification remains the authoritative record.
