#!/bin/sh
# The screenshots of the iOS app on the simulator: the title, the game and the screen with
# no answer of the server. The simulator cannot turn its network off: the workflow stops
# the game server instead. .github/workflows/ios.yml runs it two times:
#
#     sh app/shots-ios.sh boot              # at the start of the job: start the simulator
#     sh app/shots-ios.sh shots APP OUT SERVER_PID
#
# The simulator of a runner has no graphics card: it is slow. It starts while the app
# builds.
set -eu
say() { echo "shots: $(date -u +%H:%M:%S) $*"; }
UDID_FILE=${RUNNER_TEMP:-/tmp}/simulator-udid

if [ "$1" = boot ]; then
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
    say "the simulator: $device"
    echo "${device%% *}" > "$UDID_FILE"
    xcrun simctl boot "${device%% *}" || true
    exit 0
fi

APP=$2
OUT=${3:-shots}
SERVER_PID=$4
udid=$(cat "$UDID_FILE")
mkdir -p "$OUT"
n=0
until xcrun simctl list devices | grep "$udid" | grep -q Booted; do
    n=$((n + 1))
    if [ $n -ge 300 ]; then
        say "the simulator did not start in 5 minutes"
        exit 1
    fi
    sleep 1
done
say "the simulator runs"
xcrun simctl install "$udid" "$APP"
say "the app is installed"
# The output of the app has the console of the page (Capacitor writes it there). Just
# after the start of the simulator, its home screen can refuse the start of an app: try
# again.
console="$(pwd)/$OUT/ios-console.txt"
n=0
until xcrun simctl launch --stdout="$console" --stderr="$console" "$udid" com.sntran.colony; do
    n=$((n + 1))
    if [ $n -ge 20 ]; then
        say "the app did not start"
        exit 1
    fi
    sleep 15
done
say "the app started"
# The simulator of a runner draws with software: the world of the page is ready after 10
# to 40 seconds. The test build taps "Play" 60 seconds after that (prepare.mjs
# --play-after).
sleep 60
xcrun simctl io "$udid" screenshot "$OUT/ios-title.png"
say "the title"
sleep 70
xcrun simctl io "$udid" screenshot "$OUT/ios-game.png"
say "the game; stop the game server"
kill "$SERVER_PID" || true
sleep 36
xcrun simctl io "$udid" screenshot "$OUT/ios-no-answer.png"
say "the screen with no answer"
xcrun simctl spawn "$udid" log show --last 5m --predicate 'process == "App"' > "$OUT/ios-log.txt" 2>&1 || true
say "done"
