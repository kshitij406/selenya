#!/usr/bin/env bash
# Proves that a failed move is reported, changes nothing and can be retried.
# Emulator only. Needs <apk-folder>/new-debug.apk, which must be a debug build.
# Usage: tool/legacy/failures.sh <emulator-id> <apk-folder>
set -euo pipefail
device="$1"; folder="$2"
[[ "$device" == emulator-* ]] || { echo "Refusing to run on $device"; exit 1; }
cd "$(dirname "$0")"
export ADB="${ADB:-$(type -P adb)}" MSYS_NO_PATHCONV=1 # Git Bash must not rewrite device paths
package=app.lunara.mobile
adb() { "$ADB" -s "$device" "$@"; }
as_app() { adb shell "run-as $package sh -c '$1'"; }
start() { adb shell am start -n "$package/.MainActivity" >/dev/null; }
stop() { adb shell am force-stop "$package"; }
vault=shared_prefs/lunara.secure.v1.xml
database='$(find app_webview -type d -name "https_localhost_0.indexeddb.leveldb")'
fails() { # <name>: starts the app, which must say that the data has not moved
  start
  for _ in $(seq 8); do
    sleep 4
    screen=$(adb exec-out uiautomator dump /dev/tty 2>/dev/null || true)
    [[ "$screen" == *LegacyMigrationFailed* ]] && break
  done
  adb exec-out screencap -p > "$folder/failure-$1.png"
  stop
  grep -o 'LegacyMigrationFailed ([^)]*)' <<<"$screen" || { echo "FAIL: $1 was not reported"; exit 1; }
}

adb uninstall "$package" >/dev/null 2>&1 || true
adb install "$folder/old.apk" >/dev/null
start
node old_app.mjs "$device" varied "$folder/varied.json"
stop
adb install -r "$folder/new-debug.apk" >/dev/null

as_app "cp $vault files/vault.bak; sed -i /db-encryption-key/d $vault"
fails key
keys=$(as_app "grep -c db-encryption-key $vault || true") # grep fails when it counts none
[[ "$keys" == 0 ]] || { echo "FAIL: a new key was made ($keys)"; exit 1; }
as_app "cp files/vault.bak $vault"

as_app "cp -r $database files/database.bak; for f in $database/*; do echo damaged > \$f; done"
fails damaged
as_app "rm -r $database/*; cp files/database.bak/* $database/"

start; sleep 14; stop
adb install -r "$folder/inspect.apk" >/dev/null
start
for _ in $(seq 90); do
  as_app "ls files/inspection.json" >/dev/null 2>&1 && break
  sleep 1
done
adb exec-out run-as "$package" cat files/inspection.json > "$folder/failures-found.json"
node compare.mjs "$folder/varied.json" "$folder/failures-found.json"
