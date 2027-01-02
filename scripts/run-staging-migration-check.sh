#!/usr/bin/env bash
# Rehearse the release command and backup/restore on synthetic localhost data only.
set -euo pipefail
unset DATABASE_URL DIRECT_DATABASE_URL PRISMA_DATABASE_URL POSTGRES_URL POSTGRES_PRISMA_URL \
  PGHOST PGHOSTADDR PGDATABASE PGPASSFILE PGSERVICE PGSERVICEFILE PGOPTIONS
export PATH="/opt/homebrew/opt/postgresql@18/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

PG_HOST=127.0.0.1
PG_PORT="${PGPORT:-5432}"
PG_USER="${PGUSER:-$(whoami)}"
[[ "${PG_PORT}" =~ ^[0-9]+$ ]] || { echo 'Invalid local PostgreSQL port.' >&2; exit 1; }
[[ "${PG_USER}" =~ ^[a-zA-Z0-9_-]+$ ]] || { echo 'Invalid local PostgreSQL user.' >&2; exit 1; }
DB_NAME="schooldb_stage_verify_$(date +%s)_$$"
RESTORE_NAME="${DB_NAME}_restore"
[[ "${DB_NAME}" =~ ^schooldb_stage_verify_[0-9]+_[0-9]+$ ]] || exit 1
SOURCE_CREATED=0
RESTORE_CREATED=0
WORK_DIR="$(mktemp -d /tmp/schooldb-release-rehearsal.XXXXXX)"
cleanup() {
  local result=$?
  if [[ "${RESTORE_CREATED}" == 1 ]]; then dropdb -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" --if-exists --force "${RESTORE_NAME}" || echo 'WARNING: temporary restore database cleanup failed.' >&2; fi
  if [[ "${SOURCE_CREATED}" == 1 ]]; then dropdb -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" --if-exists --force "${DB_NAME}" || echo 'WARNING: temporary source database cleanup failed.' >&2; fi
  rm -rf "${WORK_DIR}"
  return "${result}"
}
trap cleanup EXIT
verify_identity() {
  local expected="$1"
  local actual
  actual="$(psql -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" -d "${expected}" -Atv ON_ERROR_STOP=1 -c "SELECT current_database() || '|' || host(inet_server_addr());")"
  [[ "${actual}" == "${expected}|127.0.0.1" ]] || { echo 'Unexpected database identity; refusing to continue.' >&2; exit 1; }
}
createdb -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" "${DB_NAME}"
SOURCE_CREATED=1
verify_identity "${DB_NAME}"
export DATABASE_URL="postgresql://${PG_USER}@${PG_HOST}:${PG_PORT}/${DB_NAME}"
export DIRECT_DATABASE_URL="${DATABASE_URL}"
echo "LOCAL RELEASE REHEARSAL: ${DB_NAME} (synthetic data only)"
node scripts/deploy-migrations.mjs
node node_modules/prisma/build/index.js migrate status
psql "${DATABASE_URL}" -v ON_ERROR_STOP=1 -q <<'SQL'
INSERT INTO "School" (id, name, slug, "updatedAt") VALUES ('release-school', 'Synthetic release fixture', 'release-fixture', NOW());
INSERT INTO "User" (id, "clerkUserId", email, "updatedAt") VALUES ('release-maker', 'synthetic-release-maker', 'release-maker@fixture.invalid', NOW());
INSERT INTO "GovernanceRequest" (id, "schoolId", kind, "entityId", "entityLabel", "entityRevision", "makerUserId", "makerName", "dueAt", "updatedAt", "financialPayload", "pendingKey")
VALUES ('release-request', 'release-school', 'FINANCIAL_REVERSAL', 'synthetic-payment', 'Synthetic retained request', NOW(), 'release-maker', 'Synthetic maker', NOW() + INTERVAL '1 day', NOW(), '{"fixture":true,"amount":"100.10"}', 'FINANCIAL_REVERSAL:synthetic-payment');
INSERT INTO "AuditLog" (id, "schoolId", "actorUserId", "actorName", "actorRole", module, action, "entityType", "entityId", summary, "approvalRef")
VALUES ('release-audit', 'release-school', 'release-maker', 'Synthetic maker', 'ACCOUNTANT', 'FEES', 'REQUESTED', 'GovernanceRequest', 'release-request', 'Synthetic migration replay fixture', 'release-request');
SQL
echo 'Replaying deployment against populated schema (must apply no migrations)...'
node scripts/deploy-migrations.mjs | tee "${WORK_DIR}/replay.log"
rg -q 'No pending migrations to apply' "${WORK_DIR}/replay.log"
node node_modules/prisma/build/index.js migrate diff --from-config-datasource --to-schema prisma/schema.prisma --exit-code
pg_dump -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" -Fc "${DB_NAME}" > "${WORK_DIR}/fixture.dump"
createdb -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" "${RESTORE_NAME}"
RESTORE_CREATED=1
verify_identity "${RESTORE_NAME}"
pg_restore -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" --exit-on-error -d "${RESTORE_NAME}" "${WORK_DIR}/fixture.dump"
export RESTORE_VERIFY_DATABASE_URL="postgresql://${PG_USER}@${PG_HOST}:${PG_PORT}/${RESTORE_NAME}"
node scripts/verify-backup-restore.mjs
# Compare complete fixture rows, not just counts, without printing their contents.
for fixture_table in School User GovernanceRequest AuditLog; do
  query="SELECT COALESCE(jsonb_agg(to_jsonb(row_data) ORDER BY id), '[]'::jsonb) FROM \"${fixture_table}\" row_data;"
  psql "${DATABASE_URL}" -Atv ON_ERROR_STOP=1 -c "${query}" > "${WORK_DIR}/source.json"
  psql "${RESTORE_VERIFY_DATABASE_URL}" -Atv ON_ERROR_STOP=1 -c "${query}" > "${WORK_DIR}/restored.json"
  cmp "${WORK_DIR}/source.json" "${WORK_DIR}/restored.json"
done
DATABASE_URL="${RESTORE_VERIFY_DATABASE_URL}" DIRECT_DATABASE_URL="${RESTORE_VERIFY_DATABASE_URL}" \
  node node_modules/prisma/build/index.js migrate diff --from-config-datasource --to-schema prisma/schema.prisma --exit-code
echo 'RELEASE REHEARSAL PASS: migration deploy/replay, populated fixture preservation, migration history, backup/restore and zero schema drift.'
