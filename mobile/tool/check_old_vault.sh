#!/usr/bin/env bash
# Installs the original app, lets it create its database key, installs this app
# over it and checks that the key still opens. Emulator only: it wipes the app.
# Usage: tool/check_old_vault.sh <emulator-id> <original app-debug.apk>
set -euo pipefail
device="$1"; old_apk="$2"
[[ "$device" == emulator-* ]] || { echo "Refusing to run on $device"; exit 1; }
cd "$(dirname "$0")/.."
adb=(adb -s "$device")
package=app.lunara.mobile

"${adb[@]}" uninstall "$package" >/dev/null 2>&1 || true
"${adb[@]}" install "$old_apk"
"${adb[@]}" shell am start -n "$package/.MainActivity" >/dev/null
saved=
for _ in $(seq 30); do
  saved=$("${adb[@]}" shell run-as "$package" grep -c db-encryption-key shared_prefs/lunara.secure.v1.xml 2>/dev/null | tr -d '\r' || true)
  [[ "$saved" == 1 ]] && break
  sleep 1
done
[[ "$saved" == 1 ]] || { echo "The original app saved no key"; exit 1; }
"${adb[@]}" shell am force-stop "$package"

flutter build apk --debug --target integration_test/old_vault_test.dart
"${adb[@]}" logcat -c
"${adb[@]}" install -r -d build/app/outputs/flutter-apk/app-debug.apk
"${adb[@]}" shell am start -n "$package/.MainActivity" >/dev/null
for _ in $(seq 40); do
  log=$("${adb[@]}" logcat -d -s flutter)
  if grep -q "All tests passed" <<<"$log"; then echo "PASS: old key opens"; exit 0; fi
  if grep -q "Some tests failed\|\[E\]" <<<"$log"; then echo "$log"; exit 1; fi
  sleep 1
done
echo "No result"; exit 1
