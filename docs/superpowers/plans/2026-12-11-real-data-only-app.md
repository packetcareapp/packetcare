# PacketCare Real-Data-Only App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make normal Flutter Android and staff-web builds use Supabase as their only runtime data source, remove visible demo flows, and produce updated web/APK builds.

**Architecture:** Keep `DataRepository` as the app's Supabase-backed boundary, but make test fixtures an explicit test-runner-only compile-time mode with a false-by-default policy and a release-mode rejection. Remove silent fallbacks to fixture data when Supabase is absent or fails, and make the app surface configuration/backend errors rather than presenting fake success or records.

**Tech Stack:** Flutter, Dart, Riverpod, `supabase_flutter`, Flutter tests, Vercel CLI.

**Spec:** `docs/superpowers/specs/2026-12-11-real-data-only-app-design.md`

## Global Constraints

- Normal debug, profile, and release app builds do not default to demo/mock accounts or records.
- Missing Supabase configuration and backend errors are surfaced clearly.
- Empty Supabase query results render as empty states; they do not generate or seed fictional or real clinical records.
- Do not insert, update, or delete production Supabase records as part of this code change.
- Do not create real Auth users or assign production user roles.
- Do not change Supabase schema, RLS, clinical workflows, or role permissions.
- Do not update the separate React landing page.
- Do not replace existing user changes to `.gitignore`, `public/downloads/packetcare.apk`, or `src/data/config.js`.
- Do not publish a production Vercel deployment without explicit approval.

## Review Focus

- `USE_MOCK_DATA` omitted in a normal debug build → mock mode remains off; pin with `AppConfig.resolveMockDataMode(explicitOverride: null, isReleaseMode: false)`.
- Test-fixture opt-in in a release build → rejected; pin with a release configuration test.
- Supabase missing or query throws → no canned records or success-shaped fallback; pin with focused auth/repository tests.
- Empty Supabase collections → empty results, not sample records; pin with repository empty-result tests.
- Demo admin OTP mode → no demo OTP is shown in app UI; pin with OTP screen coverage.

---

### Task 1: Make mock mode opt-in and fail closed

**Files:**
- Modify: `lib/config/app_config.dart`
- Modify: `lib/main.dart`
- Modify: `test/app_config_test.dart`
- Test: `test/app_config_test.dart`

**Interfaces:**
- `AppConfig.resolveMockDataMode({required bool? explicitOverride, required bool isReleaseMode}) -> bool` defaults to `false` for both debug and release; a release build must not permit the explicit fixture override.
- Runtime Supabase configuration remains read from the existing `SUPABASE_URL` and `SUPABASE_ANON_KEY` Dart defines.

- [ ] **Step 1: Write failing tests** for debug default false, release default false, explicit test-fixture opt-in in debug, and release rejection.
- [ ] **Step 2: Run `flutter test test/app_config_test.dart`** and confirm the new default/release assertions fail against the current debug-default-mock policy.
- [ ] **Step 3: Change the compile-time override to `ENABLE_TEST_FIXTURES`, default it to false, and update the config helper and release-readiness validation to reject fixture mode for release.**
- [ ] **Step 4: Ensure normal startup does not load persisted mock collections; retain persisted fixture loading only when explicit test fixtures are enabled.**
- [ ] **Step 5: Run `flutter test test/app_config_test.dart`** and confirm all policy tests pass.

### Task 2: Remove demo sign-in and OTP behavior

**Files:**
- Modify: `lib/services/auth_service.dart`
- Modify: `lib/services/admin_otp_service.dart`
- Modify: `lib/screens/auth/auth_screens.dart`
- Modify: `lib/screens/auth/admin_otp_screen.dart`
- Modify: `test/security_test.dart`
- Modify: `test/unit_and_flow_test.dart`
- Test: `test/security_test.dart`

**Interfaces:**
- `AuthService.login`, registration, password reset, and password change continue using the existing public method signatures.
- Normal login must use Supabase Auth only; username conversion remains `<username>@paketcare.local` unless the supplied value is already an email.
- Admin verification must use the existing server-backed OTP flow; no local demo code is rendered.

- [ ] **Step 1: Add failing tests** proving a demo account cannot authenticate when Supabase is not configured and release/admin OTP UI does not expose a demo code.
- [ ] **Step 2: Run the focused security/OTP tests** and confirm they fail because debug mode currently authenticates fixture accounts or exposes demo OTP.
- [ ] **Step 3: Keep fixture auth behind explicit test-fixture mode, make missing Supabase configuration return the existing clear setup error, and remove demo-only sign-in and OTP copy from the app UI.**
- [ ] **Step 4: Remove branches that return success-shaped mock results for profile/password operations when Supabase is unconfigured.**
- [ ] **Step 5: Run `flutter test test/security_test.dart test/unit_and_flow_test.dart` with `--dart-define=ENABLE_TEST_FIXTURES=true` for legacy fixture-dependent tests, and run the targeted no-config auth/OTP tests without that define.**

### Task 3: Remove repository fallbacks to mock records

**Files:**
- Modify: `lib/services/auth_service.dart` (`DataRepository`)
- Modify: `lib/services/notification_service.dart`
- Modify: `lib/services/pdf_report_generator.dart`
- Modify: `test/child_immunization_module_test.dart`
- Modify: `test/realtime_and_bhw_dashboard_test.dart`
- Modify: `test/form_validation_test.dart`
- Modify: `test/immunization_screens_smoke_test.dart`
- Modify: `test/unit_and_flow_test.dart`
- Test: `test/child_immunization_module_test.dart`

**Interfaces:**
- Existing `DataRepository` public method names and return types remain unchanged.
- Successful Supabase reads return only database rows; empty results remain empty.
- Missing Supabase configuration and failed operations propagate clear errors; they never fall through to `MockData`.

- [ ] **Step 1: Add failing tests** for empty query results and missing/unavailable Supabase configuration returning no `MockData` records.
- [ ] **Step 2: Run the focused repository tests** and confirm the current mock branch/fallback violates those expectations.
- [ ] **Step 3: Remove the mock fallback from each production data operation in `DataRepository`; preserve the explicit fixture path only for automated tests.**
- [ ] **Step 4: Remove notification and PDF report fallback reads from `MockData`; require supplied/repository data and propagate failures.**
- [ ] **Step 5: Ensure an empty child, vaccine, notification, request, or announcement query is handled as an empty collection by its existing screen state.**
- [ ] **Step 6: Run `flutter test test/child_immunization_module_test.dart test/realtime_and_bhw_dashboard_test.dart test/form_validation_test.dart test/immunization_screens_smoke_test.dart test/unit_and_flow_test.dart --dart-define=ENABLE_TEST_FIXTURES=true` and confirm pass.**

### Task 4: Remove demo documentation and verify the user-facing build

**Files:**
- Modify: `README.md`
- Modify: `test/app_launch_test.dart` only if launch behavior changes
- Test: Flutter tests and analyzer
- Build: `build/web` and `build/app/outputs/flutter-apk/app-release.apk`

**Interfaces:**
- Local normal runs and both shipped targets use the existing `SUPABASE_URL` and `SUPABASE_ANON_KEY` Dart defines.
- The React/Vite landing page and its existing APK download file are not build targets for this task.

- [ ] **Step 1: Remove README instructions that make a normal debug run or release build use demo/mock accounts; document the Supabase-only run/build commands.**
- [ ] **Step 2: Run `flutter test --dart-define=ENABLE_TEST_FIXTURES=true` and `flutter analyze`; fix only regressions caused by this change.**
- [ ] **Step 3: Run the config-policy tests without the fixture define to confirm ordinary app builds default to real-data mode.**
- [ ] **Step 4: Build Flutter web and release APK with the user-supplied public Supabase URL/key; do not print the key or copy over `public/downloads/packetcare.apk`.**
- [ ] **Step 5: Verify the Android device with the available Mobile view/device tools. If no phone is attached, provide the new APK path and manual install instructions rather than claiming installation succeeded.**
- [ ] **Step 6: Deploy the Flutter web output to a Vercel preview for the separate Flutter health-system project; verify the CLI target before deploy and do not promote production.**

## Self-Review

- Spec coverage: runtime policy/configuration is Task 1; auth and OTP are Task 2; repository and PDF/notification fallbacks plus empty results are Task 3; documentation, test suite, APK/web builds, phone availability, and Vercel preview are Task 4.
- Test strategy: each behavior starts with an assertion expected to fail, then runs the narrow test before implementation.
- No production Supabase writes or schema changes are planned.
- Existing user-modified landing-page/config/APK files are explicitly excluded.
- The user has approved an APK handoff if a physical device remains unavailable.
