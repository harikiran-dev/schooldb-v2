# PR #123 release verification — 2027-01-02

Application revision tested: `8dee4e1f42bae48ebbb5d95c57607097acc5cb60`.

## Result and environment boundary

All completed isolated checks passed. **Hosted staging acceptance is not complete.** The deployment supplied in the screenshot is explicitly labelled **Production / Current**, including its listed `vercel.app` aliases. No migrations, financial mutations, account changes, deployments or payment-provider calls were run against that deployment. Encryption implementation and keys were unchanged.

Tests used uniquely named disposable PostgreSQL databases at `127.0.0.1:5432`, synthetic school/user/payment fixtures, and local Android builds. The guarded runners removed their databases after execution. No production database was cloned. The new migration rehearsal script is local test tooling, not an application migration.

## Actual results

| Check | Result | Boundary |
| --- | --- | --- |
| Historical Phase 3 upgrade | 4 historical assertions and 16 current-schema regression assertions passed | Synthetic owners, devices, grants, succession and revocation; no encryption changes |
| Historical Phase 4 upgrade | 3 historical and 7 service/security groups passed | Non-expanding backfill, tenant FKs, templates, scopes and privacy invariants |
| Financial migration upgrade | All subsequent financial/audit migrations applied; zero Prisma schema drift | Existing synthetic historical database upgraded to current schema |
| Prisma release command | All 134 migrations deployed; `migrate status` up to date | Uses existing `scripts/deploy-migrations.mjs`, with explicitly local URLs |
| Deployment replay | No pending migrations; synthetic populated rows preserved | Tests idempotent deployment, not a destructive down-migration |
| Backup/restore | 187 tables, migration history and critical counts matched; complete School/User/GovernanceRequest/AuditLog fixture rows identical; restored schema has zero drift | Synthetic release fixtures; encrypted contact tables are empty in this particular backup fixture |
| Refund/reversal approvals | All 11 integration groups passed | Real application services and PostgreSQL; provider transport is a test adapter |
| Additional financial governance | Concessions, expenses, payroll, bulk imports and financial export checks passed | Includes independent decisions, exact currency boundaries, policy controls and revocation |
| Audit protections | Sanitization, correlation, outcomes and UPDATE/DELETE/TRUNCATE denial checks passed | Application and raw-SQL insert paths |
| API handler compatibility/security | Actual handlers accept expected requests and reject unauthenticated, forged role, cross-school and revoked-permission cases | Identity provider injected; not live Clerk HTTP E2E |
| Parent/student isolation | Linked-child/self-only queries and immediate link revocation passed | Actual queries against synthetic records |
| Web unit suite | 761 passed, 0 failures, 0 skipped | Fresh execution after dependency fix |
| SchoolDB Android | 56 fresh unit tests passed; lintDebug and assembleDebug successful | Includes HTTP 202 pending approval parsing and user/school cache separation |
| Support Android | 13 fresh unit tests passed; lintDebug and assembleDebug successful | No APK installation or publishing |

Payment checks cover duplicate concurrent submissions sharing one request, competing approvals producing one decision, preserved payment history, cross-tenant and all seven base-role boundaries, self-approval rejection, stale/expired requests, one refund command, live approver revocation, competing dispatch leases, stable refund identity after timeouts, lease recovery, concurrent provider confirmations updating the ledger once, late responses not downgrading success, and atomic rollback on invalid balances. Newly narrowed scopes and malformed nested tenant relationships fail closed.

The expected `REPORT EXPORT FAILED` diagnostic is produced by a deliberate permission-revocation test; its assertions pass and the unpublished asset is removed. Existing pg concurrency deprecation and Gradle future-version warnings remain. Local debug APK packaging reported that two native libraries could not be stripped; both builds succeeded.

## Reproduction

Use the existing installed dependencies, generated Prisma client, local PostgreSQL and Android SDK. These database runners refuse remote databases and create their own disposable names:

```bash
bash scripts/run-staging-migration-check.sh
bash scripts/run-phase3-db-integration.sh
RUN_FINANCIAL_INTEGRATION=1 bash scripts/run-phase4-db-integration.sh
npm test
```

In each Android project directory (`android`, `school-support-android`):

```bash
./gradlew --offline :app:testDebugUnitTest :app:lintDebug :app:assembleDebug
./gradlew --offline :app:testDebugUnitTest --rerun
```

`--rerun` forces fresh test execution without rebuilding all dependencies. No APK is installed, no credentials are changed, and no release is published.

Run logs from this session are in `/tmp/schooldb-pr123-staging-{db,migration,privacy-regression,unit-tests,android,support-android,android-fresh-tests,support-fresh-tests}.log`. Logs under `/tmp` are temporary; this report records the reviewable results.

## Remaining live release gates

1. Identify a separate SchoolDB preview/staging deployment running the PR revision. Verify its actual database connection is dedicated to staging; a preview URL alone does not establish database isolation. Its identity provider must also use a test instance and synthetic accounts.
2. Exercise full sign-in and backend requests with separate Accountant, School Admin approver, denied-role and second-school accounts. Test the browser UI and an Android device/emulator against that target, including pending HTTP 202 behavior, session revocation, direct API denials and retained financial history.
3. Use Cashfree sandbox credentials and sandbox payment records to verify submission, approved dispatch, webhook/reconciliation, repeated responses and uncertain network retries. No real-provider exactly-once guarantee is claimed by the adapter-based tests.
4. Review staging data migration preflight and the additive rollback procedure before any separately approved production rollout. Retain approval/audit/payment history; do not revert to a worker that initiates unapproved refunds. Production-sized lock/latency behavior is not established by these small fixtures.

No hosted staging target, test account identifiers or confirmed sandbox connection were supplied. The production screenshot is not treated as permission to run staging mutations against production. No changes from this verification session were pushed or deployed.
