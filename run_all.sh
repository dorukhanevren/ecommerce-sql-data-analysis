#!/usr/bin/env bash
# Builds the database from scratch and runs every analysis.
# Usage:  ./run_all.sh                      (uses PG* env vars, default db "ecommerce")
#         PGHOST=localhost PGUSER=postgres ./run_all.sh
set -euo pipefail
cd "$(dirname "$0")"

DB="${PGDATABASE:-ecommerce}"
PSQL=(psql -v ON_ERROR_STOP=1 -q -d "$DB")

psql -q -d postgres -tc "SELECT 1 FROM pg_database WHERE datname = '$DB'" | grep -q 1 \
  || psql -q -d postgres -c "CREATE DATABASE $DB"

echo ">> schema + seed data + indexes"
"${PSQL[@]}" -f schema.sql 2>/dev/null
"${PSQL[@]}" -f seed_data.sql > /dev/null
"${PSQL[@]}" -f performance/indexes.sql

for f in analysis/*.sql; do
  echo
  echo "================ $f ================"
  "${PSQL[@]}" -f "$f"
done
