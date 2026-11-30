#!/bin/sh
# The 3 screenshots of the Android app on the emulator: the title, the game and the screen
# with no network. The workflow .github/workflows/android.yml runs it. The app of the test
# taps "Play" by itself 6 seconds after the start (prepare.mjs --play-after).
set -eu
OUT=${1:-shots}
mkdir -p "$OUT"
adb install -r app/android/app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n com.sntran.colony/.MainActivity
sleep 5
adb exec-out screencap -p > "$OUT/android-title.png"
sleep 12
adb exec-out screencap -p > "$OUT/android-game.png"
adb shell svc wifi disable
adb shell svc data disable
sleep 6
adb exec-out screencap -p > "$OUT/android-no-network.png"
adb shell svc wifi enable
adb shell svc data enable
adb logcat -d -s Capacitor Capacitor/Console chromium > "$OUT/android-log.txt" || true
