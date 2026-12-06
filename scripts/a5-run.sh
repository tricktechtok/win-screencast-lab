#!/usr/bin/env bash
# a5c: full guest flow in one run.
# 01 Multiple users screen (toggle on, Add guest)
# 02 the page after tapping Add guest (Switch to Guest / Remove guest = guest created)
# 03 Multiple users again, back on the owner, with the Guest entry in the list
# 04 the guest session's own launcher
set -x
mkdir -p out
cp scripts/find_xy.py /tmp/find_xy.py 2>/dev/null || true
log() { echo "$*" >> out/log.txt; }

adb wait-for-device
for i in $(seq 1 60); do b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$b" = "1" ] && { log "boot_completed after $i"; break; }; sleep 5; done
for i in $(seq 1 30); do a=$(adb shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r'); [ "$a" = "stopped" ] && { log "bootanim stopped after $i"; break; }; sleep 5; done
sleep 30
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0

dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/cur.xml >/dev/null 2>&1; cp /tmp/cur.xml "out/$1.xml" 2>/dev/null; }
texts() { grep -o 'text="[^"]*"' /tmp/cur.xml 2>/dev/null | grep -v 'text=""' | sort -u | tr '\n' ' '; }
descs() { grep -o 'content-desc="[^"]*"' /tmp/cur.xml 2>/dev/null | grep -v 'content-desc=""' | sort -u | tr '\n' ' '; }
find_xy() { python3 /tmp/find_xy.py /tmp/cur.xml "$1" "$2"; }
tap_text() { dump cur; xy=$(find_xy "$1" text) || return 1; log "tap_text '$1' -> $xy"; adb shell input tap $xy; sleep 2; }
shot() { adb exec-out screencap -p > "out/$1"; log "shot $1"; }

log "== pm list users at start =="
adb shell pm list users >> out/log.txt 2>&1

# ---- 01 ----
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 6
shot 01-multiple-users.png
dump u01
log "01 texts: $(texts)"

if ! grep -qi 'Add guest' /tmp/cur.xml; then
  log "Add guest missing, enabling Allow multiple users"
  xy=$(python3 /tmp/find_xy.py /tmp/cur.xml "Allow multiple users" text)
  adb shell input tap $xy
  sleep 4
  shot 01-multiple-users.png
  dump u01
  log "01 texts after enable: $(texts)"
fi

# ---- 02: Add guest ----
tap_text "Add guest" || log "Add guest not tappable"
sleep 1
shot 02-add-guest.png
dump u02
log "02 texts: $(texts)"
log "02 users: $(adb shell pm list users | tr '\n' ' ')"

# ---- 04: switch into the guest session ----
switched=0
for cand in "Switch to Guest" "Switch to guest" "Guest"; do
  if tap_text "$cand"; then log "tapped '$cand'"; switched=1; break; fi
done
sleep 8
log "current user after switch: $(adb shell am get-current-user | tr -d '\r')"
log "users now: $(adb shell pm list users | tr '\n' ' ')"
shot 04-guest-home.png
dump u04
log "04 texts: $(texts)"
log "04 descs: $(descs)"
adb shell input keyevent KEYCODE_HOME
sleep 5
shot 04b-guest-home.png
dump u04b
log "04b texts: $(texts)"

# ---- 03: back on the owner, Multiple users with the guest listed ----
adb shell am switch-user 0 >> out/log.txt 2>&1 || adb shell am start-user 0 >> out/log.txt 2>&1
sleep 12
log "current user after going back: $(adb shell am get-current-user | tr -d '\r')"
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 7
shot 03-user-list.png
dump u03
log "03 texts: $(texts)"
log "03 descs: $(descs)"

log "== final pm list users =="
adb shell pm list users >> out/log.txt 2>&1
ls -l out
