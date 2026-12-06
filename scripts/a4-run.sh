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
adb shell pm grant com.google.android.googlequicksearchbox android.permission.RECORD_AUDIO 2>&1 | tee out/perm.txt
adb shell pm list packages | grep -i -E 'googlequicksearchbox|vending' | tee out/gsa-installed.txt
echo "--- host audio ---" | tee out/audio.txt
pactl info 2>&1 | tee -a out/audio.txt
pactl list short sources 2>&1 | tee -a out/audio.txt
pactl list short sinks 2>&1 | tee -a out/audio.txt
ls -l /tmp/hum44.wav 2>&1 | tee -a out/audio.txt
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "out/$1.xml" >/dev/null 2>&1; }
tap_text() {
  dump ui-last
  python3 - "$1" <<'PY' > /tmp/xy.txt
import sys,re,xml.etree.ElementTree as ET
t=sys.argv[1].lower()
try:
    root=ET.parse('out/ui-last.xml')
except Exception:
    sys.exit(1)
for n in root.iter('node'):
    hay=(n.get('text','')+' '+n.get('content-desc','')).lower()
    if t in hay:
        m=re.findall(r'\d+',n.get('bounds',''))
        if len(m)==4:
            x1,y1,x2,y2=map(int,m); print((x1+x2)//2,(y1+y2)//2); break
PY
  if read -r x y < /tmp/xy.txt && [ -n "$x" ]; then echo "tap '$1' at $x,$y"; adb shell input tap "$x" "$y"; return 0; fi
  echo "no element for '$1'"; return 1
}
adb shell screenrecord --size 1080x1920 --bit-rate 12000000 --time-limit 180 /sdcard/a4.mp4 &
REC=$!
sleep 2
dismiss_anr
adb shell monkey -p com.google.android.googlequicksearchbox -c android.intent.category.LAUNCHER 1 2>&1 | tail -2
sleep 15
dismiss_anr
adb exec-out screencap -p > out/01-google-app.png
dump ui1
for t in "No thanks" "Skip" "Not now" "Got it" "Continue" "Accept"; do tap_text "$t" && sleep 2; done
adb exec-out screencap -p > out/01b-after-prompts.png
dump ui2
tap_text "Search by voice" || tap_text "Voice search" || tap_text "mic"
sleep 4
adb exec-out screencap -p > out/02-after-mic.png
dump ui3
# start the hum BEFORE tapping the song pill so audio is already flowing
echo "--- playing hum into virtual mic (loop) ---" | tee -a out/audio.txt
( for i in 1 2 3; do paplay --device=vmic /tmp/hum44.wav; done ) > /tmp/paplay.log 2>&1 &
HUMPID=$!
sleep 2
tap_text "Search a song"
for i in 1 2 3 4 5 6; do
  sleep 2
  adb exec-out screencap -p > out/0$((5+i))-song-$i.png
  adb shell uiautomator dump /sdcard/s$i.xml >/dev/null 2>&1; adb pull /sdcard/s$i.xml out/song-$i.xml >/dev/null 2>&1
  echo "--- step $i ---" | tee -a out/audio.txt
  grep -o 'text="[^"]*"' out/song-$i.xml 2>/dev/null | grep -v 'text=""' | head -6 | tee -a out/audio.txt
done
wait $HUMPID 2>/dev/null || true
adb shell dumpsys audio 2>/dev/null | grep -i -E 'recording|input' | head -20 | tee -a out/audio.txt
wait $REC || true
adb pull /sdcard/a4.mp4 out/a4.mp4 || true
ls -l out
