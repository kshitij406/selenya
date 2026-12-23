#!/usr/bin/env bash
# Proves that a cloud backup made by the original app can be restored here:
#   1. the backup Worker runs locally with its own storage
#   2. the original app runs in Chrome and backs up test data to it
#   3. Dart restores it over HTTP and compares every record
# Needs Chrome (set CHROME if it is elsewhere). Uses ports 5173, 8787 and 9334.
set -euo pipefail
cd "$(dirname "$0")/../.."
chrome="${CHROME:-C:/Program Files/Google/Chrome/Application/chrome.exe}"
work="$PWD/build/cloud_backup"
rm -rf "$work"
mkdir -p "$work"

# Windows keeps a server's children alive when only the shell is stopped.
stop() {
  if command -v taskkill >/dev/null; then
    taskkill //F //T //PID "$(cat "/proc/$1/winpid")" >/dev/null 2>&1 || true
  else
    kill "$1" 2>/dev/null || true
  fi
}
for port in 5173 8787; do
  if curl -s -o /dev/null "http://localhost:$port/"; then
    echo "Port $port is in use." >&2
    exit 1
  fi
done
(cd ../workers/backup && exec node node_modules/wrangler/bin/wrangler.js dev \
  --local --port 8787 --persist-to "$work/worker") >"$work/worker.log" 2>&1 &
worker=$!
(cd ../app && exec node node_modules/vite/bin/vite.js --port 5173 --strictPort) >"$work/app.log" 2>&1 &
app=$!
trap 'stop $worker; stop $app' EXIT
for url in http://localhost:8787/ http://localhost:5173/; do
  for _ in $(seq 60); do
    curl -s -o /dev/null "$url" && break
    sleep 0.5
  done
done

node tool/cloud_backup/old_app.mjs http://localhost:5173 http://localhost:8787 \
  "$chrome" "$work/chrome" "$work/backup.json"
CLOUD_BACKUP="$work/backup.json" flutter test --no-pub \
  test/data/transfer_test.dart --plain-name 'real cloud backup'
