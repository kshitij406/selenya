#!/usr/bin/env bash
# Shows one screen with seeded data on an emulator and takes a screenshot.
#   bash tool/preview.sh build                      build and install (debug)
#   bash tool/preview.sh <seed.json|none> <route> <out.png> [settings json]
# A route is pushed on top of Today, or opened directly when it starts with
# "=" (tabs). "-" stays on the first screen. The date is 2026-07-15.
# This replaces the app installed on the emulator. Never run it on a phone
# that holds real data.
set -euo pipefail
export MSYS_NO_PATHCONV=1
device=${DEVICE:-emulator-5554}
case $device in emulator-*) ;; *) echo "Only for emulators." >&2; exit 1 ;; esac
adb="${LOCALAPPDATA:-$HOME}/Android/Sdk/platform-tools/adb"
command -v "$adb" >/dev/null || adb=adb
here=$(cd "$(dirname "$0")/.." && pwd)
if [ "$1" = build ]; then
  cd "$here"
  flutter build apk --debug -t tool/preview.dart
  "$adb" -s "$device" install -r build/app/outputs/flutter-apk/app-debug.apk
  exit
fi
state="$here/build/preview"
mkdir -p "$state"
python - "$1" "$2" "${4:-{\}}" >"$state/state.json" <<'PY'
import json, sys
seed, route, settings = sys.argv[1:4]
print(json.dumps({
    'file': None if seed == 'none' else json.load(open(seed, encoding='utf-8')),
    'route': None if route == '-' else route,
    'settings': json.loads(settings),
    'now': '2026-07-15T10:00:00',
}))
PY
curl -s -o /dev/null localhost:8123/ ||
  (cd "$state" && nohup python -m http.server 8123 >/dev/null 2>&1 &)
"$adb" -s "$device" shell am force-stop app.lunara.mobile
"$adb" -s "$device" shell am start -W -n app.lunara.mobile/.MainActivity >/dev/null
sleep "${WAIT:-6}"
"$adb" -s "$device" exec-out screencap -p >"$3"
