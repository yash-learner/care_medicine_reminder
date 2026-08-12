#!/usr/bin/env bash
# Per-boot startup for the Care Medicine Reminder Cloud Agent environment.
# Brings up the PostgreSQL server and waits until it accepts connections.
set -euo pipefail

if ! sudo -u postgres pg_isready -q 2>/dev/null; then
  echo "Starting PostgreSQL..."
  sudo pg_ctlcluster 16 main start 2>/dev/null || sudo service postgresql start || true
fi

for _ in $(seq 1 30); do
  if sudo -u postgres pg_isready -q 2>/dev/null; then
    echo "PostgreSQL is ready."
    exit 0
  fi
  sleep 1
done

echo "PostgreSQL did not become ready in time." >&2
exit 1
