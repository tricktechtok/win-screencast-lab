#!/usr/bin/env bash
# a4: real Google app on a Play Store image: open app, tap mic, Search a song, feed hum, capture result.
set -x
mkdir -p out
adb wait-for-device
echo "== waiting for full boot =="
for i in $(seq 1 60); do b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$b" = "1" ] && { echo "boot_completed after $i"; break; }; sleep 5; done
for i in $(seq 1 30); do a=$(adb shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r'); [ "$a" = "stopped" ] && { echo "bootanim stopped after $i"; break; }; sleep 5; done
echo "== settling =="
sleep 30
tap_text_placeholder() { :; }
dismiss_anr() {
  adb shell uiautomator dump /sdcard/anr.xml >/dev/null 2>&1
  adb pull /sdcard/anr.xml /tmp/anr.xml >/dev/null 2>&1
  if grep -q "isn.t responding" /tmp/anr.xml 2>/dev/null; then
    echo "ANR dialog present, tapping Wait"
    tap_text "Wait" || adb shell input keyevent KEYCODE_BACK
    sleep 3
  fi
}
adb shell settings put global window_animation_scale 0
adb shell input keyevent KEYCODE_HOME; sleep 3
adb shell screenrecord --size 1080x1920 --bit-rate 12000000 --time-limit 240 /sdcard/a4.mp4 &
REC=$!
sleep 2
adb shell monkey -p com.google.android.googlequicksearchbox -c android.intent.category.LAUNCHER 1 2>&1 | tail -2
sleep 15
adb exec-out screencap -p > out/01-google-app.png
dump ui1
tap_words() { for t in "$@"; do tap_text "$t" && sleep 2; done; }
tap_words "NO THANKS" "No thanks" "Not now" "Not Now" "SKIP" "Skip" "Got it" "Continue"
adb exec-out screencap -p > out/02-after-prompts.png
dump ui2
echo "--- playing hum into virtual mic (loop) ---" | tee -a out/audio.txt
( for i in 1 2 3 4; do paplay --device=vmic /tmp/hum44.wav; done ) > /tmp/paplay.log 2>&1 &
HUMPID=$!
sleep 2
tap_text "Voice search" || tap_text "Search by voice" || tap_text "mic"
sleep 4
adb exec-out screencap -p > out/03-listening.png
dump ui3
tap_words "Search a song" "Search a song or hum"
for i in 1 2 3 4 5 6; do
  sleep 2
  adb exec-out screencap -p > "out/1$i-song-$i.png"
  adb shell uiautomator dump /sdcard/s$i.xml >/dev/null 2>&1; adb pull /sdcard/s$i.xml "out/song-$i.xml" >/dev/null 2>&1
  echo "--- step $i ---" | tee -a out/audio.txt
  grep -o 'text="[^"]*"' "out/song-$i.xml" 2>/dev/null | grep -v 'text=""' | head -6 | tee -a out/audio.txt
  if grep -q "Sign in to personalize" "out/song-$i.xml" 2>/dev/null; then
    tap_words "NO THANKS"
    tap_text "Voice search"
    sleep 3
    tap_words "Search a song"
  fi
done
wait $HUMPID 2>/dev/null || true
adb shell dumpsys audio 2>/dev/null | grep -i -E 'recording|input' | head -20 | tee -a out/audio.txt
wait $REC || true
adb pull /sdcard/a4.mp4 out/a4.mp4 || true
ls -l out
