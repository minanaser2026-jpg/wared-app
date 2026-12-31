#!/usr/bin/env bash
# تصوير شاشات المعاينة: بيثبّت النسخة، بيفتحها، وبيصوّر كل شاشة وبعدها يدوس
# على المنطقة المخفية اللي بتنقّل للشاشة اللي بعدها. كله على المحاكي.
set +e
PKG=com.wared.app
COUNT=${RD_COUNT:-6}
SCHOOLS=${RD_SCHOOLS:-A}
OUT=screenshots
mkdir -p "$OUT" logcat

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done' || echo BOOT-TIMEOUT
adb shell wm size 720x1280
adb shell wm density 320
adb shell settings put global hide_error_dialogs 1
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
sleep 4

for school in $SCHOOLS; do
  echo "=== SCHOOL $school"
  adb install -r "/tmp/rd/rd-$school.apk" 2>&1 | tail -1
  adb logcat -c >/dev/null 2>&1
  adb shell am force-stop $PKG
  sleep 1
  adb shell am start -W -n $PKG/.MainActivity 2>&1 | grep -i -E "status|error" | head -2
  sleep 12
  for i in $(seq 1 "$COUNT"); do
    n=$(printf "%02d" "$i")
    adb exec-out screencap -p > "$OUT/rd-$school-$n.png"
    echo "shot rd-$school-$n $(wc -c < "$OUT/rd-$school-$n.png") bytes"
    adb shell input tap 42 142
    sleep 2
  done
  adb logcat -d 2>/dev/null | grep -E "RD>|flutter|AndroidRuntime|FATAL" | tail -60 > "logcat/rd-$school.txt"
  adb shell am force-stop $PKG
  sleep 2
done
echo "RD-CAPTURE-DONE"
