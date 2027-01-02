# PR #123 native and sandbox verification

## Scope and safeguards

This pass followed the user's request for synthetic `/demo` testing only. No production school records, account permissions, gateway configuration or encryption were changed. No real or sandbox refund was dispatched. No keys or authentication tokens are recorded here.

There were no connected Android devices. A fresh Android 15 / API 35 ARM64 emulator was created at `/tmp/schooldb-pr123-native-avd`, named `schooldb_pr123_verify`, serial `emulator-5580`. The existing Pixel_8_Pro profile was not used or modified. Tests used a test Clerk publishable key and `SCHOOLDB_API_BASE_URL=http://10.0.2.2:9/`, preventing application API calls to production. These are native emulator fixture tests, not signed-in `/demo` backend E2E or physical-device certification.

## Cashfree sandbox

The configured credentials were sent only to the application's known sandbox host, `sandbox.cashfree.com`, with the existing API version `2025-01-01`. A read-only GET for deliberately nonexistent order `pr123-sandbox-readonly-probe` returned HTTP 404, code `order_not_found`, type `invalid_request_error`. This establishes an authenticated sandbox response; it is not proof of a completed refund.

No paid sandbox order linked to a synthetic `/demo` payment was supplied. Previously observed `/demo` gateway records showed live settlement evidence and were excluded. The deployed application's global gateway mode was not switched, since that could affect other schools. A full sandbox refund/confirmation/webhook test remains blocked on a verified paid sandbox fixture and an isolated application path configured for sandbox. A standalone provider simulation would not establish SchoolDB approval or webhook correctness.

Cashfree documents that simulation requires an existing order and payment: [Simulate Payment](https://www.cashfree.com/docs/api-reference/payments/previous/v2023-08-01/simulation/simulate-payment). Its [Order Pay reference](https://www.cashfree.com/docs/api-reference/payments/latest/payments/order-pay) also describes account enablement prerequisites; no account capability or security setting was changed to obtain them.

## Main Android instrumentation — passed (re-run after fixes)

After restoring `FLAG_SECURE` in `MainActivity.kt` and aligning stale Compose selectors with the current UI (without weakening any assertion), `connectedDebugAndroidTest` completed on `schooldb_pr123_verify` (`emulator-5580`) with **15 tests: 15 passed, 0 failed, 0 skipped**.

Passed suites include:

- `MainActivitySmokeTest.sensitiveContentIsProtectedFromScreenshots` — verified `FLAG_SECURE` is set on `MainActivity.window`.
- `MainActivitySmokeTest.firstSignInShowsSchoolSelectionBeforeAuthentication` — verified current sign-in flow (`Continue with Google`, `WhatsApp code` expander → `Find your school` → `Enter school name or code…`).
- `MainActivitySmokeTest.rememberedSchoolReloadsFromStorageAndPrefillsSignIn` — verified remembered school reload and prefill across WhatsApp and Email OTP views.
- `SchoolPickerTest.selectsSchoolByName` — aligned placeholder selector to `Enter school name or code…`.
- `WorkspaceOptionPickerTest.searchSelectAndCancelInLightTheme` & `searchSelectAndCancelInDarkTheme` — aligned search placeholder (`Search Subject…`), scoped option click to `Role.RadioButton`, and used `Close` content description.
- `FinancialApprovalContractTest` (all 3 tests passed on Android's platform JSON implementation):
  - HTTP 202 preserves the pending approval request ID and does not imply a completed refund.
  - HTTP 403 remains a forbidden, non-retryable approval failure.
  - HTTP 409 remains a non-retryable competing-decision conflict.

Local result artifacts:

- `android/app/build/reports/androidTests/connected/debug/index.html`
- `android/app/build/outputs/androidTest-results/connected/debug/TEST-schooldb_pr123_verify(AVD) - 15-_app-.xml`

## Support Android instrumentation — passed (re-run after fixes)

After applying the same `WorkspaceOptionPickerTest` selector alignment, the support app's `connectedDebugAndroidTest` completed on `emulator-5580` with **7 tests: 7 passed, 0 failed, 0 skipped**. Neither `emulator-5554` nor any physical device was touched.

Result report: `school-support-android/app/build/reports/androidTests/connected/debug/index.html`.

## Release status

Emulator instrumentation is now **green: 22/22 passed (15 main + 7 support, 0 failed, 0 skipped)**. Both apps also passed `testDebugUnitTest`, `lintDebug`, `assembleDebug`, and `assembleDebugAndroidTest`. End-to-end signed-in native `/demo` flows against the deployed backend, physical-device behavior, and a full provider sandbox refund/webhook cycle remain unverified (blocked on an explicitly synthetic paid sandbox order and isolated sandbox app path). See [live demo verification](PR123_DEMO_VERIFICATION.md) for the separately completed reversal, rejection, cancellation and permission checks.
