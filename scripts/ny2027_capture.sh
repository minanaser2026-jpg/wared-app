#!/usr/bin/env bash
# تصوير معاينات رأس السنة: تثبيت، تشغيل تمهيدي (عشان الفتح يبقى سريع)،
# وبعدين تسجيل ١٤ ثانية بنفتح التطبيق جواه + سكرين في نفس اللحظة. كله على المحاكي.
set +e
PKG=com.wared.app
OUT=screenshots
mkdir -p "$OUT" videos

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done' || echo BOOT-TIMEOUT
adb shell wm size 720x1280
adb shell wm density 320
adb shell settings put global hide_error_dialogs 1
sleep 4

shoot() {  # $1 رقم النسخة، $2 مسار الـapk
  local n="$1" apk="$2"
  echo "=== VARIANT $n"
  adb install -r "$apk" 2>&1 | tail -1
  adb logcat -c >/dev/null 2>&1
  # تشغيل تمهيدي: بيسخّن الـapk عشان الفتح في الفيديو يبقى فوري
  adb shell am force-stop $PKG
  adb shell am start -W -n $PKG/.MainActivity 2>&1 | grep -i -E "status|error|activity" | head -3
  sleep 14
  adb shell am force-stop $PKG
  sleep 2
  adb shell rm -f /sdcard/ny$n.mp4
  # الفتح جوه نافذة التسجيل + السكرين في اللحظة اللي الشاشة بتبقى ظاهرة فيها
  ( sleep 2; adb shell am start -n $PKG/.MainActivity 2>&1 | head -2 ) &
  ( sleep 11; adb exec-out screencap -p > "$OUT/ny-$n.png" ) &
  adb shell screenrecord --time-limit 14 --bit-rate 6000000 /sdcard/ny$n.mp4
  wait
  sleep 1
  adb pull /sdcard/ny$n.mp4 "videos/ny-$n.mp4" >/dev/null 2>&1
  adb logcat -d 2>/dev/null | grep -i -E "flutter|AndroidRuntime|FATAL|com.wared.app.*(crash|died)" | tail -25
  ls -l "$OUT/ny-$n.png" "videos/ny-$n.mp4" 2>/dev/null
  adb shell am force-stop $PKG
  sleep 2
}

shoot 1 /tmp/ny1.apk
shoot 2 /tmp/ny2.apk
shoot 3 /tmp/ny3.apk
shoot 4 /tmp/ny4.apk
shoot 5 /tmp/ny5.apk

echo "=== ICON ON LAUNCHER"
adb shell input keyevent KEYCODE_HOME
sleep 8
adb exec-out screencap -p > "$OUT/ny-icon-home.png"
ls -l "$OUT/ny-icon-home.png"
echo "NY-CAPTURE-DONE"
