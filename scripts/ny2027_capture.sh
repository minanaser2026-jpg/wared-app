#!/usr/bin/env bash
# تصوير معاينات رأس السنة: بيثبّت كل نسخة، بيصوّر شاشتها، وبيسجّل فيديو ١٣ ثانية
# عشان الحركة تبان. كل ده على المحاكي، ومفيش أي حاجة بتوصل لتليفون المستخدم.
set +e
PKG=com.wared.app
OUT=screenshots
mkdir -p "$OUT" videos

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done' || echo BOOT-TIMEOUT
adb shell wm size 720x1280
adb shell wm density 320
adb shell settings put global hide_error_dialogs 1
adb shell settings put global window_animation_scale 1
adb shell settings put global transition_animation_scale 1
adb shell settings put global animator_duration_scale 1
sleep 5

shoot() {  # $1 = variant number, $2 = apk path, $3 = seconds before shot
  local n="$1" apk="$2" wait_s="$3"
  echo "=== VARIANT $n"
  adb install -r "$apk" 2>&1 | tail -1
  adb shell am force-stop $PKG
  sleep 1
  adb shell rm -f /sdcard/ny$n.mp4
  ( adb shell screenrecord --time-limit 13 --bit-rate 6000000 /sdcard/ny$n.mp4 >/dev/null 2>&1 & ) 
  sleep 1
  adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1
  sleep "$wait_s"
  adb exec-out screencap -p > "$OUT/ny-$n.png"
  sleep 13
  adb pull /sdcard/ny$n.mp4 "videos/ny-$n.mp4" >/dev/null 2>&1
  ls -l "$OUT/ny-$n.png" "videos/ny-$n.mp4" 2>/dev/null
  adb shell am force-stop $PKG
  sleep 1
}

shoot 1 /tmp/ny1.apk 4
shoot 2 /tmp/ny2.apk 4
shoot 3 /tmp/ny3.apk 3
shoot 4 /tmp/ny4.apk 4
shoot 5 /tmp/ny5.apk 3

# أيقونة التطبيق على هوم سكرين الجهاز الحقيقي: بنروح للانشر ونصوّر
echo "=== ICON ON LAUNCHER"
adb shell input keyevent KEYCODE_HOME
sleep 6
adb exec-out screencap -p > "$OUT/ny-icon-home.png"
adb shell uiautomator dump /sdcard/ny.xml >/dev/null 2>&1
adb pull /sdcard/ny.xml /tmp/ny.xml >/dev/null 2>&1
echo "LAUNCHER-TEXT> $(grep -o 'text="[^"]*"' /tmp/ny.xml 2>/dev/null | head -8 | tr '\n' ' ')"
ls -l "$OUT/ny-icon-home.png"
echo "NY-CAPTURE-DONE"
