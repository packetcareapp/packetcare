# PacketCare Release Readiness Checklist

Use this checklist for the re-demonstration. It distinguishes code verification from
external evidence that requires stakeholder or deployment access.

| Requirement | Evidence needed | Status |
|---|---|---|
| Parent mobile and staff web | Production builds and role-routing tests | Implemented |
| Required field markers and warnings | Widget tests | Implemented |
| BHW-validated actual forms | Approved copy or photograph of the official forms | Sign-off form created; pending stakeholder signature |
| Admin OTP | Local OTP tests and deployed SMS/email test | Code implemented; live delivery pending |
| No production demo accounts | Landing source test and release build test | Implemented |
| Desktop responsive UI | Screenshots from a 1440px browser | Implemented in code; external verification pending |
| Valid credentials | Supabase project, deployment, and account tests | Hosted deployment pending |
| BHW account approval | Pending-to-active account test in hosted environment | Implemented in code; hosted test pending |
| Staff account creation | Administrator Edge Function deployment test | Implemented; hosted test pending |
| Offline cloud sync | Supabase queue test and offline/reconnect test | Implemented; hosted test pending |
| Stakeholder coordination | Interview notes and sign-off | Sign-off template created; pending stakeholder session |
| Panel re-demonstration | Date, panelists, and acceptance notes | Runbook created; pending scheduled panel session |

## Panel evidence to retain

- 1440px and 390px screenshots.
- Screenshot or video of required-field warnings.
- Production login without demo credentials.
- Administrator OTP SMS or email delivery.
- Pending BHW registration followed by administrator approval.
- Parent schedule visibility and BHW child registration.
- Offline record saved locally and synchronized after reconnect.
