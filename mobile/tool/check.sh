#!/usr/bin/env bash
# Format check, static analysis and tests. Run from anywhere.
set -euo pipefail
cd "$(dirname "$0")/.."
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
