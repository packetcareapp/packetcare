# PacketCare Panel Re-Demonstration Runbook

## Demonstration details

| Field | Record |
|---|---|
| Date | |
| Venue / link | |
| Panelists | |
| Demonstrator | |
| Production APK / web version | |
| Supabase project / deployment reference | |

## Pre-demonstration checks

- [ ] Production release build is used, not a mock-data APK.
- [ ] Supabase migrations and Edge Functions are deployed.
- [ ] No credentials or demo accounts are shown on the login page or landing page.
- [ ] A valid administrator, BHW, nurse, and parent account exist.
- [ ] Required-field warnings have been visually checked.
- [ ] BHW and panel have the signed official-form comparison.
- [ ] Mobile and desktop devices are connected to stable internet.
- [ ] SMS/email OTP delivery is tested once before the panel.
- [ ] Backup screenshots/video and the APK are available offline.

## Demonstration sequence

1. **Production login**
   - Demonstrate valid email/username and password authentication.
   - Submit an empty login and show required-field warnings.

2. **Parent mobile experience**
   - Show the parent dashboard, child schedule, visit dates, and reminders.
   - Confirm that the parent cannot register or edit clinical records.

3. **BHW web/desktop experience**
   - Show the desktop sidebar and BHW child registration flow.
   - Demonstrate the official record fields, Purok selection, and required-field validation.

4. **Nurse clinical flow**
   - Record a vaccine dose and date.
   - Demonstrate that only the nurse can record clinical administration.

5. **Administrator OTP**
   - Sign in as an administrator.
   - Request an SMS or email code.
   - Enter the code and reach the administrator dashboard.

6. **Account approval**
   - Show a pending BHW registration.
   - Approve the BHW as an administrator.
   - Confirm that the account can sign in only after approval.

7. **Responsive behavior**
   - Demonstrate 1440px desktop navigation and tables.
   - Demonstrate 390px mobile navigation and cards.

8. **Offline/reconnection**
   - Save a field record while offline.
   - Reconnect and confirm the queued record synchronizes.

9. **Privacy and audit**
   - Show role-specific route restrictions.
   - Demonstrate correction/reversal audit trail behavior.

## Acceptance recording

| Requirement | Panel result | Comment / required follow-up |
|---|---|---|
| Parent mobile experience | [ ] Accepted [ ] Needs revision | |
| BHW desktop experience | [ ] Accepted [ ] Needs revision | |
| Official form alignment | [ ] Accepted [ ] Needs revision | |
| Required-field validation | [ ] Accepted [ ] Needs revision | |
| Admin OTP | [ ] Accepted [ ] Needs revision | |
| Production login security | [ ] Accepted [ ] Needs revision | |
| Desktop responsiveness | [ ] Accepted [ ] Needs revision | |
| Overall re-demonstration | [ ] Accepted [ ] Needs revision | |

## Panel decision

- [ ] The revised system is accepted.
- [ ] The system requires minor revisions.
- [ ] The system requires major revisions.

Attach the recorded run, screenshots, issue list, and minutes after the session.

