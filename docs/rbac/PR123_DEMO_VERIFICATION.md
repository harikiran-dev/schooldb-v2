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

## Interrupted test — cleanup remains required

Vice Principal Demo submitted a request for synthetic cash receipt `DEMO2000-990-176e67637b9c8e0050b9cba3a75fddc9` (Nisha Demo 0990, ₹2). The note is:

> PR123 demo-only self-approval prevention check by the requester School Admin. Cancel without reversing this synthetic receipt.

The submission dialog closed, but an app update interrupted work before the request's persisted status, self-approval controls or cancellation could be verified. Browser tools were unavailable after restart. **Treat this request as potentially pending.** A signed-in demo administrator should locate this exact receipt and cancel its pending request, preserving audit history. Do not approve it. No approval or cancellation of this request was attempted by the agent. Its final state and the self-approval browser test are unverified.

## Local fixes from observed UI behavior

- `ApprovalInbox.tsx`: refresh server-rendered summary cards after reloading the queue; reload a conflicting decision's queue before showing the error, so a losing reviewer can see another reviewer's completed decision.
- Financial approvals page: show the administrator-only audit link to School Admins, avoiding the known denied route for Accountants. Backend authorization remains unchanged.

These fixes are local and have not been pushed or deployed. Type-check, lint, the local production build, the secret scan and 761 unit tests passed. The pending-count issue was reproduced live: the Pending tab updated to zero after cancellation while the summary card stayed at one until a page reload. The fixes have not been verified on the deployed UI.

## Release limitations

GitHub deployment metadata for the supplied promoted deployment identified commit `43c2629cb67285e8d42f5e3258f10a9d95137afa`. Compared with dependency-fix commit `8dee4e1f`, it was seven commits behind (CI fixture/cleanup changes and dependency updates). The production smoke results must not be represented as validation of a deployment containing that dependency fix. No promotion or redeployment was performed.

Existing isolated verification remains separate: 134-migration deploy/replay and backup/restore, all 11 refund/reversal integration groups, 761 web tests, 56 main Android tests and 13 support Android tests, plus both Android lint/debug builds. See [isolated release report](PR123_STAGING_CHECKS.md).

Still unverified live: final cleanup of the interrupted self-approval fixture, full self-approval denial through the browser, independent rejection, gateway sandbox dispatch/webhooks, native Android bearer/device flows, permission revocation during an in-flight live operation, and production-scale performance. Production testing authorization is session-specific and must not be assumed for future work.
