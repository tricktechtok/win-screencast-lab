#!/usr/bin/env bash
set -x
LOG=/tmp/android/log.txt
mkdir -p /tmp/android/shots /tmp/android/log
exec > >(tee -a $LOG) 2>&1
export ANDROID_HOME=$HOME/android
export ANDROID_SDK_ROOT=$HOME/android
export PATH=$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH
echo "== env =="
nproc; free -g; java -version 2>&1 | head -2
ls -l /dev/kvm || true
echo "== download cmdline tools =="
mkdir -p $ANDROID_HOME/cmdline-tools
for url in https://dl.google.com/android/repository/commandlinetools-linux-13114758_latest.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip; do
  echo "trying $url"
  if curl -sSL --fail -o /tmp/clt.zip "$url"; then echo "got $url"; break; fi
done
ls -l /tmp/clt.zip
unzip -q /tmp/clt.zip -d $ANDROID_HOME/cmdline-tools
mv $ANDROID_HOME/cmdline-tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest
echo "== sdkmanager =="
yes | sdkmanager --licenses > /tmp/android/log/licenses.txt 2>&1
sdkmanager --install "platform-tools" "emulator" "system-images;android-34;google_apis_playstore;x86_64" 2>&1 | tail -20
echo "== emulator audio help =="
emulator -help-audio 2>&1 | head -30 || true
emulator -help 2>&1 | grep -i -A2 'audio' | head -40 || true
echo "== create avd =="
echo no | avdmanager create avd -n t -k "system-images;android-34;google_apis_playstore;x86_64" -d pixel_6 --force
echo "== boot =="
emulator -avd t -no-window -no-audio -gpu swiftshader_indirect -no-snapshot -no-boot-anim -no-metrics > /tmp/android/log/emulator.txt 2>&1 &
adb start-server
adb wait-for-device
for i in $(seq 1 60); do
  b=$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  echo "boot check $i: '$b'"
  [ "$b" = "1" ] && break
  sleep 5
done
adb shell getprop ro.build.version.release
adb shell pm list packages | grep -i -E 'googlequicksearchbox|vending' || true
adb shell wm size
echo "== screenrecord start =="
adb shell screenrecord --size 720x1560 --bit-rate 6000000 --time-limit 180 /sdcard/demo.mp4 > /tmp/android/log/rec.txt 2>&1 &
sleep 2
adb shell screencap -p /sdcard/s0.png; adb pull /sdcard/s0.png /tmp/android/shots/s0-home.png
echo "== launch google app =="
adb shell monkey -p com.google.android.googlequicksearchbox -c android.intent.category.LAUNCHER 1 2>&1 | tail -3
sleep 12
adb shell screencap -p /sdcard/s1.png; adb pull /sdcard/s1.png /tmp/android/shots/s1-google.png
adb shell uiautomator dump /sdcard/ui1.xml > /dev/null 2>&1; adb pull /sdcard/ui1.xml /tmp/android/log/ui1.xml > /dev/null 2>&1
echo "== try song search activity =="
adb shell am start -n com.google.android.googlequicksearchbox/com.google.android.apps.gsa.queryentry.QueryEntryActivity 2>&1 | tail -3
sleep 6
adb shell screencap -p /sdcard/s2.png; adb pull /sdcard/s2.png /tmp/android/shots/s2-queryentry.png
echo "== tap mic if present (uiautomator by desc) =="
adb shell uiautomator dump /sdcard/ui2.xml > /dev/null 2>&1; adb pull /sdcard/ui2.xml /tmp/android/log/ui2.xml > /dev/null 2>&1
grep -o 'content-desc="[^"]*"' /tmp/android/log/ui2.xml | sort -u | head -30
echo "== done probe =="
adb shell pkill -INT screenrecord || true
sleep 3
adb pull /sdcard/demo.mp4 /tmp/android/demo-android.mp4 || true
ls -l /tmp/android/demo-android.mp4 || true
cp /tmp/android/log/*.txt /tmp/android/log/*.xml /tmp/android/shots/*.png /tmp/android/ 2>/dev/null || true
ls -la /tmp/android
