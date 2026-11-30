#!/bin/sh
# The 3 screenshots of the iOS app on the simulator: the title, the game and the screen with
# no answer of the server. The simulator cannot turn its network off: the workflow stops
# the game server instead. .github/workflows/ios.yml runs it.
set -eu
APP=$1
OUT=${2:-shots}
SERVER_PID=$3
mkdir -p "$OUT"
device=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; d=json.load(sys.stdin)["devices"]; print(next(x["udid"] for r in d for x in d[r] if x["name"].startswith("iPhone")))')
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$APP"
xcrun simctl launch "$device" com.sntran.colony
sleep 5
xcrun simctl io "$device" screenshot "$OUT/ios-title.png"
sleep 12
xcrun simctl io "$device" screenshot "$OUT/ios-game.png"
kill "$SERVER_PID" || true
sleep 36
xcrun simctl io "$device" screenshot "$OUT/ios-no-answer.png"
