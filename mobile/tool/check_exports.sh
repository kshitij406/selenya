#!/usr/bin/env bash
# Proves exports open in both directions between the original app and this one:
#   1. the TypeScript app writes files (transfer.json)
#   2. Dart opens them, then writes its own files (dart_exports/)
#   3. the TypeScript app opens those and compares every record
set -euo pipefail
cd "$(dirname "$0")/.."

(cd ../app && npx vitest run --config scripts/fixtures/vitest.config.ts transfer)
WRITE_DART_EXPORTS=1 flutter test test/data/transfer_test.dart
(cd ../app && npx vitest run --config scripts/fixtures/vitest.check.config.ts)
