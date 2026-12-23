#!/usr/bin/env bash
# Proves that updating the original app keeps every record. Emulator only,
# because it erases the app. Runs one scenario:
#   tool/legacy/run.sh <emulator-id> <apk-folder> <scenario> [kills]
# Scenarios: empty, varied, large, unanswered, version-1, version-2. VIA_APK names
# a build of this app in the folder that is installed and opened in between. With [kills], the app
# is killed that many times while it is moving the data. The folder holds
# old.apk (original, debug), new.apk (this app) and inspect.apk
# (this app built with --debug --target tool/legacy/inspect.dart).
set -euo pipefail
device="$1"; folder="$2"; scenario="$3"; kills="${4:-0}"
[[ "$device" == emulator-* ]] || { echo "Refusing to run on $device"; exit 1; }
cd "$(dirname "$0")"
export ADB="${ADB:-adb}"
package=app.lunara.mobile
adb() { command "$ADB" -s "$device" "$@"; }
start() { adb shell am start -n "$package/.MainActivity" >/dev/null; }

adb uninstall "$package" >/dev/null 2>&1 || true
adb install "$folder/old.apk" >/dev/null
start
node old_app.mjs "$device" "$scenario" "$folder/$scenario.json"
adb shell am force-stop "$package"

adb logcat -c
if [ -n "${VIA_APK:-}" ]; then
  adb install -r "$folder/$VIA_APK" >/dev/null
  start
  sleep "${SETTLE:-9}"
  adb shell am force-stop "$package"
fi
adb install -r "$folder/${NEW_APK:-new.apk}" >/dev/null
for ((i = 1; i <= kills; i++)); do
  start
  # Later each time, so every stage of the move gets hit.
  sleep "$(awk "BEGIN { print ${KILL_FROM:-0.6} + $i * ${KILL_STEP:-0.5} }")"
  adb shell am force-stop "$package"
  # Only possible when new.apk is a debug build: what did the kill leave?
  if adb exec-out run-as "$package" tar -cf - files 2>/dev/null > "$folder/files.tar"; then
    python state.py "$folder/files.tar" "$i"
  fi
done
start
sleep "${SETTLE:-9}"
adb exec-out screencap -p > "$folder/$scenario-after.png"
adb shell am force-stop "$package"
# Nothing that was saved may appear in the log.
if adb logcat -d | grep -E "plain 🌙|sk-ant-test|sk-legacy-plain|left arm|Žofie|OLDX"; then
  echo "FAIL: private data in the log"; exit 1
fi

adb install -r "$folder/inspect.apk" >/dev/null
start
for _ in $(seq 90); do
  adb shell "run-as $package ls files/inspection.json" >/dev/null 2>&1 && break
  sleep 1
done
adb shell "run-as $package ls files/inspection.json" >/dev/null || { echo "FAIL: no inspection"; exit 1; }
adb exec-out run-as "$package" cat files/inspection.json > "$folder/$scenario-found.json"
node compare.mjs "$folder/$scenario.json" "$folder/$scenario-found.json"
