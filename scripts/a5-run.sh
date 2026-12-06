#!/usr/bin/env bash
# a5: Multiple users / Add guest on the real Settings app of the emulator.
# Captures: 01 Multiple users screen, 02 right after Add guest, 03 user list with the guest, 04 guest launcher.
set -x
mkdir -p out
cp scripts/find_xy.py /tmp/find_xy.py 2>/dev/null || true
cp scripts/switch_state.py /tmp/switch_state.py 2>/dev/null || true
log() { echo "$*" >> out/log.txt; }

adb wait-for-device
for i in $(seq 1 60); do b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r'); [ "$b" = "1" ] && { log "boot_completed after $i"; break; }; sleep 5; done
for i in $(seq 1 30); do a=$(adb shell getprop init.svc.bootanim 2>/dev/null | tr -d '\r'); [ "$a" = "stopped" ] && { log "bootanim stopped after $i"; break; }; sleep 5; done
log "settling"
sleep 30
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0

dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/cur.xml >/dev/null 2>&1; cp /tmp/cur.xml "out/$1.xml" 2>/dev/null; }
texts() { grep -o 'text="[^"]*"' /tmp/cur.xml 2>/dev/null | grep -v 'text=""' | sort -u | tr '\n' ' '; }
descs() { grep -o 'content-desc="[^"]*"' /tmp/cur.xml 2>/dev/null | grep -v 'content-desc=""' | sort -u | tr '\n' ' '; }
find_xy() { python3 /tmp/find_xy.py /tmp/cur.xml "$1" "$2"; }
tap_text() { dump cur; xy=$(find_xy "$1" text) || return 1; log "tap_text '$1' -> $xy"; adb shell input tap $xy; sleep 3; }
tap_id()   { dump cur; xy=$(find_xy "$1" id)   || return 1; log "tap_id '$1' -> $xy";   adb shell input tap $xy; sleep 3; }
shot() { adb exec-out screencap -p > "out/$1"; log "shot $1"; }
state() { dump cur; python3 /tmp/switch_state.py /tmp/cur.xml "$1" 2>/dev/null; }

log "== pm list users =="
adb shell pm list users >> out/log.txt 2>&1
log "== current user =="
adb shell am get-current-user >> out/log.txt 2>&1

# ---- 01: Multiple users screen ----
adb shell am start -a android.settings.USER_SETTINGS >> out/log.txt 2>&1
sleep 6
shot 01-multiple-users.png
dump u01
log "01 texts: $(texts)"
log "01 descs: $(descs)"

# if the intent did not land on the multiple users screen, walk Settings > System > Multiple users
if ! grep -qi 'multiple users\|add guest\|add user' /tmp/cur.xml; then
  log "intent did not land, walking Settings"
  adb shell am start -a android.settings.SETTINGS >> out/log.txt 2>&1
  sleep 5
  tap_text "System" || tap_id "dashboard_tile_pref_com.android.settings.SYSTEM_DASHBOARD" || true
  sleep 2
  dump u01b
  log "settings-system texts: $(texts)"
  tap_text "Multiple users" || true
  sleep 3
  shot 01-multiple-users.png
  dump u01
  log "01b texts: $(texts)"
fi

# make sure "Allow multiple users" is switched on
st=$(state "Allow multiple users")
log "allow-multiple-users state: $st"
if echo "$st" | grep -qi '^false'; then
  xy=$(python3 /tmp/find_xy.py /tmp/cur.xml "Allow multiple users" text)
  log "toggling Allow multiple users at $xy"
  adb shell input tap $xy
  sleep 3
  dump u01c
  log "state after toggle: $(state 'Allow multiple users')"
  shot 01-multiple-users.png
fi

# ---- 02: tap Add guest ----
added=0
for cand in "Add guest" "Add a guest" "Guest" "Add user" "Add someone new" "Add people"; do
  if tap_text "$cand"; then log "tapped candidate: $cand"; added=1; break; fi
done
if [ "$added" = "0" ]; then
  log "no add-guest control found; dumping what is on screen"
  dump u02-none
  log "02-none texts: $(texts)"
  log "02-none descs: $(descs)"
fi
sleep 2
shot 02-add-guest.png
dump u02
log "02 texts: $(texts)"
log "02 descs: $(descs)"
log "02 current user: $(adb shell am get-current-user | tr -d '\r')"

# a confirmation dialog may need Continue / OK
for cand in "Continue" "OK" "Add" "Yes" "START"; do
  if grep -qi "text=\"$cand\"" /tmp/cur.xml 2>/dev/null; then
    tap_text "$cand" && { log "confirmed with $cand"; shot 02-add-guest.png; dump u02; break; }
  fi
done
sleep 4
log "after confirm current user: $(adb shell am get-current-user | tr -d '\r')"
log "users now: $(adb shell pm list users | tr '\n' ' ')"
shot 02b-after-add.png
dump u02b
log "02b texts: $(texts)"

cur=$(adb shell am get-current-user | tr -d '\r')
if [ "$cur" != "0" ]; then
  # ---- 04: guest session launcher ----
  adb shell input keyevent KEYCODE_HOME
  sleep 6
  shot 04-guest-home.png
  dump u04
  log "04 texts: $(texts)"
  log "04 descs: $(descs)"
  adb shell input keyevent KEYCODE_HOME
  sleep 3
  shot 04-guest-home-2.png
  dump u04b
  # back to the owner
  adb shell am switch-user 0
  sleep 10
  log "switched back, current user: $(adb shell am get-current-user | tr -d '\r')"
fi

# ---- 03: user list with the guest visible ----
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
