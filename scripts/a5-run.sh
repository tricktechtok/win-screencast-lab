#!/usr/bin/env bash
# a5d: install F-Droid in the owner account, then show the guest session without it.
# 01 owner home, 02 owner app drawer (F-Droid there), 03 Multiple users, 04 after Add guest,
# 05 guest home, 06 guest app drawer (no F-Droid), 07 guest Settings > Multiple users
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
drawer() { adb shell input keyevent KEYCODE_HOME; sleep 3; adb shell input swipe 540 2150 540 650 260; sleep 4; }

# ---- install F-Droid in the owner account ----
curl -sSL -o /tmp/fdroid.apk https://f-droid.org/F-Droid.apk
ls -l /tmp/fdroid.apk >> out/log.txt 2>&1
adb install -r /tmp/fdroid.apk >> out/log.txt 2>&1
log "installed packages: $(adb shell pm list packages 2>/dev/null | grep -i fdroid | tr '\n' ' ')"

# ---- 01/02: owner launcher ----
adb shell input keyevent KEYCODE_HOME
sleep 5
shot 01-owner-home.png
dump u01
log "01 texts: $(texts)"
drawer
shot 02-owner-drawer.png
dump u02
log "02 texts: $(texts)"
log "02 descs: $(descs)"
adb shell input swipe 540 1600 540 900 260
sleep 3
shot 02b-owner-drawer.png
dump u02b
log "02b texts: $(texts)"
adb shell input keyevent KEYCODE_HOME
sleep 3

# ---- 03/04: Multiple users and Add guest ----
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 6
shot 03-multiple-users.png
dump u03
log "03 texts: $(texts)"
tap_text "Add guest" || log "Add guest not tappable"
sleep 2
shot 04-after-add.png
dump u04
log "04 texts: $(texts)"
log "04 users: $(adb shell pm list users | tr '\n' ' ')"

# ---- switch into the guest ----
for cand in "Switch to Guest" "Switch to guest"; do
  if tap_text "$cand"; then log "tapped '$cand'"; break; fi
done
sleep 10
log "current user: $(adb shell am get-current-user | tr -d '\r')"
adb shell input keyevent KEYCODE_HOME
sleep 5
shot 05-guest-home.png
dump u05
log "05 texts: $(texts)"
drawer
shot 06-guest-drawer.png
dump u06
log "06 texts: $(texts)"
log "06 descs: $(descs)"
adb shell input swipe 540 1600 540 900 260
sleep 3
shot 06b-guest-drawer.png
dump u06b
log "06b texts: $(texts)"
adb shell input keyevent KEYCODE_HOME
sleep 3

# ---- 07: settings inside the guest session ----
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 7
shot 07-guest-settings.png
dump u07
log "07 texts: $(texts)"
log "07 descs: $(descs)"

adb shell am switch-user 0 >> out/log.txt 2>&1 || true
sleep 8
log "back on owner: $(adb shell am get-current-user | tr -d '\r')"
log "== final pm list users =="
adb shell pm list users >> out/log.txt 2>&1
ls -l out
