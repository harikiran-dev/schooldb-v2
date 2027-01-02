# PR #123 — live demo verification

## Authorization and boundaries

The user authorized production testing for this session only, restricted to test accounts and records in tenant `/demo`. Real school records and encryption were excluded. The supplied mobile login was used through the normal OTP flow; no credentials or OTPs are retained in this report. Existing linked Accountant Demo and Vice Principal Demo profiles were used. No roles, grants, financial policies, encryption settings, keys or migrations were changed. No payment-provider refund was dispatched.

## Observed results

- Production homepage and database health returned HTTP 200. Unauthenticated finance/mobile requests returned HTTP 401. A mobile-context request without the required school-context header was rejected with `School context is required`; this does not certify native bearer authentication.
- Accountant Demo accessed the finance inbox as `Accountant Requester`, without Approve/Reject controls.
- Synthetic cash receipt `DEMO2000-490-176e67637b9c8e0050b9cba3a75fddc9` belongs to Nisha Demo 0490 (`DEMO2000-0490`), amount ₹2. Its initial status was SUCCESS.
- First reversal request `cmyek7i1r000008l2ir3b6jbr` was queued without reversing the receipt. A repeat submission with a different reason was rejected with `A payment adjustment request already exists`; the queue contained one pending request. The requester cancelled it, leaving retained CANCELLED history and an unchanged receipt.
- A second request, `cmyekfneb000008l7o30skaki`, was submitted by Accountant Demo for the same fixture. Switching to the existing Vice Principal Demo identity yielded `School Admin Approver` and independent decision controls.
- Two browser tabs submitted competing approvals for this pending request. After refresh, both showed one APPROVED request and the previous CANCELLED request, with zero pending requests. This is an observed competing-browser test, not a measurement of database lock overlap.
- The receipt remains visible as VOID. The collection total changed from ₹3,81,45,815 to ₹3,81,45,813, exactly ₹2. The receipt was retained rather than deleted. This synthetic reversal is an intentional retained test adjustment; it was not undone through direct database edits.
- The demo audit page showed one application APPROVED event for `cmyekfneb000008l7o30skaki`, correlation `248a0e3d-ec44-46a7-8875-b63bd76c4af3`, and one FeePayment database update associated with transaction correlation `db:2299986`. It also showed request/cancellation records and the Accountant's server authorization denial when opening audit logs. No raw audit metadata was exported.
- Accountant audit navigation displayed a generic page error rather than an explanatory access-denied screen. Audit history later confirmed a server denial, and no audit data was displayed to that account.
- The Cashfree page described LIVE payments and showed settlement evidence. Those records were not treated as synthetic merely because they were in `/demo` or had a small amount. No refund, reconciliation button, new gateway order or provider dispatch was initiated.

## Interrupted test — cleanup completed on resumed verification

Vice Principal Demo submitted a request for synthetic cash receipt `DEMO2000-990-176e67637b9c8e0050b9cba3a75fddc9` (Nisha Demo 0990, ₹2). The note is:

> PR123 demo-only self-approval prevention check by the requester School Admin. Cancel without reversing this synthetic receipt.

An app update initially interrupted verification. Browser access was subsequently restored through the installed supported browser runtime. The agent verified request `cmyeklcy6000408l29wvbugp5` was PENDING while signed in as its maker, Vice Principal Demo. No Approve or Reject buttons were available (both counts zero). The agent cancelled the exact request and verified CANCELLED history and zero pending requests. The audit event has correlation `a1fd27aa-26f0-4db1-b2be-7a02ef2ef069`. The self-approval UI restriction is verified; a forged backend self-approval request was not attempted live.

### Additional resumed checks

- Accountant Demo submitted an independent rejection fixture for the same synthetic receipt, request `cmyekujcp000708l21nwshi43`. Vice Principal Demo rejected it. The audit shows REJECTED with correlation `49b97a2f-9083-4492-abd2-1772606257d7` and its matching Accountant request event. The receipt remains ₹2 / SUCCESS.
- The School Admin queue ended with four retained requests: 0 pending, 1 approved, 1 rejected and 2 cancelled. The Accountant queue contains only its three requests (1 approved, 1 rejected, 1 cancelled), excluding the other maker's cancelled request. No test request remains pending in the verified queues.
- Receptionist Demo was selected through the existing linked-profile switcher. Direct navigation to `/demo/fees/approvals` returned `School Not Found`, exposing no approval information. This verifies the visible denial outcome, not its exact HTTP status.
- The original Accountant Demo profile was restored and its final queue was verified as zero pending. No additional payments were voided, funds dispatched, grants modified or encryption changed during this resumed pass.
- Role switching to Receptionist Demo and later Accountant Demo selected the intended profile but remained on the switch-account screen until direct navigation. This is an observed navigation issue; permissions were not changed to work around it.

## Local fixes from observed UI behavior

- `ApprovalInbox.tsx` and `fees/approvals/page.tsx`: committed in `ee2c9959` (`Refresh approval inbox after decisions`) — refreshes server-rendered summary cards after reloading the queue, reloads the queue on HTTP 409 conflicts, and hides the administrator-only audit link from Accountants. Backend authorization remains unchanged.
- `AccountSwitcher.tsx`: added a `didNavigate` fallback guard after `signIn.finalize()` so switching linked profiles always navigates to `/{schoolSlug}` even if Clerk's `navigate` callback is not invoked. No permissions were changed.

`npm run typecheck`, `npm run lint`, and `npm test` (**761 passed, 0 failed, 0 skipped**) passed after the `AccountSwitcher.tsx` fix. The `ee2c9959` and `AccountSwitcher.tsx` fixes have not yet been verified on a promoted deployment.

## Release limitations

GitHub deployment metadata checked on 2027-01-02 still shows **Production** at commit `43c2629cb67285e8d42f5e3258f10a9d95137afa`, behind dependency-fix commit `8dee4e1f` and inbox-refresh commit `ee2c9959`. The earlier production smoke results must not be represented as validation of newer commits. No promotion or redeployment was performed.

Existing isolated verification remains separate: 134-migration deploy/replay and backup/restore, all 11 refund/reversal integration groups, 761 web tests, main and support Android unit/lint/debug builds, and **22/22 passing native emulator instrumentation tests** (15 main + 7 support on `emulator-5580`). See [isolated release report](PR123_STAGING_CHECKS.md) and [native and sandbox verification results](PR123_NATIVE_SANDBOX_CHECKS.md).

Still unverified live: forged backend self-approval denial, paid Cashfree sandbox refund dispatch/webhooks, signed-in native Android bearer/device flows against `/demo`, physical-device verification, permission revocation during an in-flight live operation, and production-scale performance. Available gateway orders showed live settlement evidence, so they were not used as sandbox fixtures. Production testing authorization is session-specific and must not be assumed for future work.
