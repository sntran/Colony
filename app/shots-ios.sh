#!/bin/sh
# The 3 screenshots of the iOS app on the simulator: the title, the game and the screen with
# no answer of the server. The simulator cannot turn its network off: the workflow stops
# the game server instead. .github/workflows/ios.yml runs it.
#
#     sh app/shots-ios.sh APP OUT SERVER_PID
set -eu
APP=$1
OUT=${2:-shots}
SERVER_PID=$3
mkdir -p "$OUT"
say() { echo "shots: $(date -u +%H:%M:%S) $*"; }

# The newest iPhone of the newest runtime of iOS.
device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
runtimes = sorted((r for r in devices if "iOS" in r), key=lambda r: [int(n) for n in r.rsplit("iOS-", 1)[-1].split("-") if n.isdigit()])
for runtime in reversed(runtimes):
    phones = [d for d in devices[runtime] if d["name"].startswith("iPhone")]
    if phones:
        print(phones[-1]["udid"], phones[-1]["name"], runtime)
        break
')
udid=${device%% *}
say "the simulator: $device"

xcrun simctl boot "$udid" || true
n=0
until xcrun simctl list devices | grep "$udid" | grep -q Booted; do
    n=$((n + 1))
    if [ $n -ge 300 ]; then
        say "the simulator did not start in 5 minutes"
        exit 1
    fi
    sleep 1
done
say "the simulator started; wait for its first screen"
sleep 30

xcrun simctl install "$udid" "$APP"
say "the app is installed"
xcrun simctl launch "$udid" com.sntran.colony
say "the app started"
sleep 10
xcrun simctl io "$udid" screenshot "$OUT/ios-title.png"
sleep 16
xcrun simctl io "$udid" screenshot "$OUT/ios-game.png"
say "stop the game server"
kill "$SERVER_PID" || true
sleep 36
xcrun simctl io "$udid" screenshot "$OUT/ios-no-answer.png"
xcrun simctl spawn "$udid" log show --last 3m --predicate 'process == "App"' > "$OUT/ios-log.txt" 2>&1 || true
say "done"
