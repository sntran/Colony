#!/bin/sh
# The 3 screenshots of the Android app on the emulator: the title, the game and the screen
# with no network. The workflow .github/workflows/android.yml runs it. The app of the test
# taps "Play" by itself 16 seconds after the start of its code (prepare.mjs --play-after).
# The emulator draws with software: the page loads in about 6 seconds.
set -eu
OUT=${1:-shots}
mkdir -p "$OUT"
say() { echo "shots: $(date -u +%H:%M:%S) $*"; }
# The emulator is slow: the launcher can stop to answer, and the system then shows a dialog
# over the app. Hide the dialogs of errors, and stop the launcher before each picture.
calm() {
    adb shell am force-stop com.google.android.apps.nexuslauncher > /dev/null 2>&1 || true
    adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null 2>&1 || true
    sleep 1
}
adb shell settings put global hide_error_dialogs 1 || true

adb install -r app/android/app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.sntran.colony/.MainActivity
say "the app started"
sleep 14
calm
adb exec-out screencap -p > "$OUT/android-title.png"
sleep 16
calm
adb exec-out screencap -p > "$OUT/android-game.png"

# No network: airplane mode. The emulator can keep its connection to the machine (10.0.2.2)
# in airplane mode: a rule of the firewall of the emulator refuses it too.
say "no network"
adb shell cmd connectivity airplane-mode enable || true
adb shell svc wifi disable || true
adb shell svc data disable || true
if adb root > /dev/null 2>&1; then
    adb wait-for-device
    adb shell iptables -I OUTPUT -d 10.0.2.2 -p tcp -j REJECT --reject-with tcp-reset || true
fi
sleep 8
calm
adb exec-out screencap -p > "$OUT/android-no-network.png"
adb shell iptables -D OUTPUT -d 10.0.2.2 -p tcp -j REJECT --reject-with tcp-reset || true
adb shell cmd connectivity airplane-mode disable || true
adb shell svc wifi enable || true
adb shell svc data enable || true
adb logcat -d -s Capacitor Capacitor/Console chromium > "$OUT/android-log.txt" || true
say "done"
