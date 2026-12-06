#!/usr/bin/env bash
# a4: real Google app on a Play Store image: open app, tap the search-bar mic, dismiss the sign-in sheet,
# then tap "Search a song" by resource-id and feed a hum into the virtual mic while capturing the result.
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

dump() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml /tmp/cur.xml >/dev/null 2>&1
  cp /tmp/cur.xml "out/$1.xml" 2>/dev/null || true
}
find_xy() { python3 /tmp/find_xy.py /tmp/cur.xml "$1" "$2"; }
tap_text() { dump cur; xy=$(find_xy "$1" text) || return 1; echo "tap_text '$1' -> $xy"; adb shell input tap $xy; sleep 2; }
tap_id()   { dump cur; xy=$(find_xy "$1" id)   || return 1; echo "tap_id '$1' -> $xy";   adb shell input tap $xy; sleep 2; }
has()      { grep -qi "$1" /tmp/cur.xml; }

dismiss_sheet() {
  for attempt in 1 2 3; do
    dump cur
    if has "Sign in to personalize"; then
      echo "sign-in sheet present, dismissing (attempt $attempt)"
      tap_text "NO THANKS" || tap_text "No thanks" || tap_text "Not now" || adb shell input keyevent KEYCODE_BACK
      sleep 2
    else
      echo "no sign-in sheet"
      return 0
    fi
  done
  return 1
}

adb shell input keyevent KEYCODE_HOME; sleep 3
adb shell screenrecord --size 1080x1920 --bit-rate 12000000 --time-limit 240 /sdcard/a4.mp4 &
REC=$!
sleep 2
adb shell monkey -p com.google.android.googlequicksearchbox -c android.intent.category.LAUNCHER 1 2>&1 | tail -2
sleep 15
adb exec-out screencap -p > out/01-google-app.png
dump ui1
dismiss_sheet || true
adb exec-out screencap -p > out/02-after-prompts.png

echo "--- playing hum into virtual mic (loop) ---" | tee -a out/audio.txt
( for i in 1 2 3 4 5 6; do paplay --device=vmic /tmp/hum44.wav; done ) > /tmp/paplay.log 2>&1 &
HUMPID=$!
sleep 2

# open the voice surface: mic inside the search pill, else the voice-search node
tap_id "voice_search" || tap_id "logo_view" || tap_text "Voice search" || tap_text "mic"
sleep 5
adb exec-out screencap -p > out/03-listening.png
dump ui3
dismiss_sheet || true
adb exec-out screencap -p > out/04-voice-surface.png
dump ui4

if tap_id "search_a_song"; then
  echo "tapped Search a song by id"
elif tap_text "Listen for music"; then
  echo "tapped Search a song by content-desc"
else
  echo "Search a song button not found on this screen"
fi
sleep 2
adb exec-out screencap -p > out/05-after-song-tap.png
for i in 1 2 3 4 5 6 7 8; do
  sleep 2
  adb exec-out screencap -p > "out/1$i-song-$i.png"
  dump "song-$i"
  echo "--- step $i ---" | tee -a out/audio.txt
  grep -o 'text="[^"]*"' "out/song-$i.xml" 2>/dev/null | grep -v 'text=""' | head -8 | tee -a out/audio.txt
done
wait $HUMPID 2>/dev/null || true
adb shell dumpsys audio 2>/dev/null | grep -i -E 'recording|input' | head -20 | tee -a out/audio.txt
wait $REC || true
adb pull /sdcard/a4.mp4 out/a4.mp4 || true
ls -l out
