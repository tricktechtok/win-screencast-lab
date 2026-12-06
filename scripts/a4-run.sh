#!/usr/bin/env bash
# a4: real Google app on a Play Store image: open app, dismiss prompts, tap "Search a song", feed hum, capture result.
set -x
mkdir -p out
cp scripts/find_xy.py /tmp/find_xy.py 2>/dev/null || true
adb wait-for-device
echo "== waiting for full boot =="
for i in $(seq 1 60); do b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$b" = "1" ] && { echo "boot_completed after $i"; break; }; sleep 5; done
for i in $(seq 1 30); do a=$(adb shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r'); [ "$a" = "stopped" ] && { echo "bootanim stopped after $i"; break; }; sleep 5; done
echo "== settling =="
sleep 30
adb shell settings put global window_animation_scale 0

dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "/tmp/$1.xml" >/dev/null 2>&1; cp "/tmp/$1.xml" /tmp/cur.xml 2>/dev/null || true; }

find_xy() {
  python3 /tmp/find_xy.py /tmp/cur.xml "$1" "$2"
}

tap_text() {
  dump cur
  xy=$(find_xy "$1" text) || return 1
  echo "tap_text '$1' -> $xy"
  adb shell input tap $xy
  sleep 2
}
tap_id() {
  dump cur
  xy=$(find_xy "$1" id) || return 1
  echo "tap_id '$1' -> $xy"
  adb shell input tap $xy
  sleep 2
}
tap_words() { for t in "$@"; do tap_text "$t" && return 0; done; return 1; }

adb shell input keyevent KEYCODE_HOME; sleep 3
adb shell screenrecord --size 1080x1920 --bit-rate 12000000 --time-limit 240 /sdcard/a4.mp4 &
REC=$!
sleep 2
adb shell monkey -p com.google.android.googlequicksearchbox -c android.intent.category.LAUNCHER 1 2>&1 | tail -2
sleep 15
adb exec-out screencap -p > out/01-google-app.png
dump ui1
tap_words "NO THANKS" "No thanks" "Not now" "Not Now" "SKIP" "Skip" "Got it" "Continue"
adb exec-out screencap -p > out/02-after-prompts.png
dump ui2

echo "--- playing hum into virtual mic (loop) ---" | tee -a out/audio.txt
( for i in 1 2 3 4 5 6; do paplay --device=vmic /tmp/hum44.wav; done ) > /tmp/paplay.log 2>&1 &
HUMPID=$!
sleep 2

if ! tap_id "search_a_song"; then
  tap_text "Voice search" || tap_id "logo_view" || tap_text "mic"
  sleep 4
fi
adb exec-out screencap -p > out/03-listening.png
dump ui3

tap_id "search_a_song" || tap_text "Search a song" || tap_text "Listen for music"
for i in 1 2 3 4 5 6 7 8; do
  sleep 3
  adb exec-out screencap -p > "out/1$i-song-$i.png"
  dump "song-$i"
  cp /tmp/cur.xml "out/song-$i.xml" 2>/dev/null || true
  echo "--- step $i ---" | tee -a out/audio.txt
  grep -o 'text="[^"]*"' "out/song-$i.xml" 2>/dev/null | grep -v 'text=""' | head -8 | tee -a out/audio.txt
done
wait $HUMPID 2>/dev/null || true
adb shell dumpsys audio 2>/dev/null | grep -i -E 'recording|input' | head -20 | tee -a out/audio.txt
wait $REC || true
adb pull /sdcard/a4.mp4 out/a4.mp4 || true
ls -l out
