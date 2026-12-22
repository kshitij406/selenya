#!/usr/bin/env bash
# Proves that the update can go on without old records it cannot read, asks
# first, and gets them back from Settings once the old copy is readable.
# Emulator only. Needs <apk-folder>/new-debug.apk, which must be a debug build.
# Usage: tool/legacy/unreadable.sh <emulator-id> <apk-folder>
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
database='$(find app_webview -type d -name "https_localhost_0.indexeddb.leveldb")'
tap() { # <text>: waits for it, scrolling down, and taps it
  for _ in $(seq 15); do
    screen=$(adb exec-out uiautomator dump /dev/tty 2>/dev/null || true)
    if point=$(python tap_point.py "$1" <<<"$screen"); then
      adb shell input tap $point; sleep 2; return
    fi
    [[ -z "${2:-}" ]] || adb shell input swipe 500 1600 500 900 400
    sleep 1
  done
  adb exec-out screencap -p > "$folder/unreadable-stuck.png"
  echo "FAIL: \"$1\" never appeared"; exit 1
}
shows() { [[ "$(adb exec-out uiautomator dump /dev/tty 2>/dev/null)" == *"$1"* ]]; }

adb uninstall "$package" >/dev/null 2>&1 || true
adb install "$folder/old.apk" >/dev/null
start; node old_app.mjs "$device" varied "$folder/varied.json"; stop
as_app "cp -r $database files/database.good"
start; node old_app.mjs "$device" damage -; stop
adb install -r "$folder/new-debug.apk" >/dev/null

start; sleep 8
shows 'Continue without' && { echo 'FAIL: offered after one failure'; exit 1; }
tap 'Try again'
sleep 3; adb exec-out screencap -p > "$folder/unreadable-offer.png"
tap 'Continue without 3 records' scroll
sleep 4; adb exec-out screencap -p > "$folder/unreadable-notice.png"
tap 'Got it'
stop
start; sleep 5
shows 'has been rebuilt' && { echo 'FAIL: the notice came back'; exit 1; }
stop
as_app "rm -r $database/*; cp files/database.good/* $database/"
start; sleep 5
tap 'Settings'
tap 'could not be read'
tap 'Try to read them again' scroll
sleep 5; adb exec-out screencap -p > "$folder/unreadable-recovered.png"
stop
adb install -r "$folder/inspect.apk" >/dev/null
start
for _ in $(seq 90); do
  as_app "ls files/inspection.json" >/dev/null 2>&1 && break
  sleep 1
done
adb exec-out run-as "$package" cat files/inspection.json > "$folder/unreadable-found.json"
node compare.mjs "$folder/varied.json" "$folder/unreadable-found.json"
