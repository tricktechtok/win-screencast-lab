#!/usr/bin/env bash
# a5b: Multiple users / Add guest on the real Settings app of the emulator.
# 01 Multiple users screen (toggle on, Add guest visible)
# 02 right after Add guest (confirmation dialog if the build shows one)
# 03 user list with the guest visible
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

log "== pm list users =="
adb shell pm list users >> out/log.txt 2>&1

# ---- 01: the Multiple users screen as it is ----
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 6
shot 01-multiple-users.png
dump u01
log "01 texts: $(texts)"
log "01 descs: $(descs)"

# multiple users is already enabled when the Add guest row exists; only switch it on if the row is missing
if ! grep -qi 'Add guest' /tmp/cur.xml; then
  log "Add guest not present, enabling Allow multiple users"
  xy=$(python3 /tmp/find_xy.py /tmp/cur.xml "Allow multiple users" text)
  adb shell input tap $xy
  sleep 4
  shot 01-multiple-users.png
  dump u01
  log "01 texts after enable: $(texts)"
fi

# ---- 02: Add guest ----
if tap_text "Add guest"; then
  log "tapped Add guest"
else
  log "Add guest row not tappable"
fi
sleep 1
shot 02-add-guest.png
dump u02
log "02 texts: $(texts)"
log "02 current user: $(adb shell am get-current-user | tr -d '\r')"
sleep 4
shot 02b-after-add.png
dump u02b
log "02b texts: $(texts)"
log "02b current user: $(adb shell am get-current-user | tr -d '\r')"
log "02b users: $(adb shell pm list users | tr '\n' ' ')"

# a confirmation dialog on some builds
for cand in "Continue" "OK" "Add" "Start"; do
  if grep -qi "text=\"$cand\"" /tmp/cur.xml 2>/dev/null; then
    tap_text "$cand" && { log "confirmed with $cand"; sleep 2; shot 02c-confirmed.png; dump u02c; log "02c texts: $(texts)"; }
    break
  fi
done

cur=$(adb shell am get-current-user | tr -d '\r')
log "current user after add: $cur"

if [ "$cur" != "0" ]; then
  # ---- 04: the guest session's own launcher ----
  adb shell input keyevent KEYCODE_HOME
  sleep 5
  shot 04-guest-home.png
  dump u04
  log "04 texts: $(texts)"
  log "04 descs: $(descs)"
  sleep 3
  shot 04b-guest-home-2.png
  dump u04b
  log "04b texts: $(texts)"
  # back to the owner
  adb shell am switch-user 0 >> out/log.txt 2>&1 || adb shell am start-user 0 >> out/log.txt 2>&1
  sleep 12
  log "back on owner, current user: $(adb shell am get-current-user | tr -d '\r')"
fi

# ---- 03: user list with the guest in it ----
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 6
shot 03-user-list.png
dump u03
log "03 texts: $(texts)"
log "03 descs: $(descs)"
log "03 current user: $(adb shell am get-current-user | tr -d '\r')"

log "== final pm list users =="
adb shell pm list users >> out/log.txt 2>&1
ls -l out
