#!/usr/bin/env bash
# تسجيل ٣ فيديوهات قصيرة لشريط التنقل الزجاجي، كل واحد بنسخة مختلفة،
# بمقاس شاشة المستخدم وبثلاث أزرار.
set -u
APKDIR="${1:-out}"
WANT_SIZE="${2:-728x1578}"
WANT_DPI="${3:-320}"
MODE="${4:-threebutton}"
OUT="${5:-screenshots}"
mkdir -p "$OUT"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put global window_animation_scale 0 >/dev/null 2>&1
adb shell settings put global transition_animation_scale 0 >/dev/null 2>&1
adb shell settings put global animator_duration_scale 1 >/dev/null 2>&1

echo "=== مقاس الشاشة"
adb shell wm size "$WANT_SIZE" >/dev/null 2>&1
adb shell wm density "$WANT_DPI" >/dev/null 2>&1
if [ "$MODE" = "threebutton" ]; then
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
else
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1
fi
sleep 3
echo "SIZE=$(adb shell wm size | tr -d '\r' | tr '\n' ' ')"

size=$(adb shell wm size 2>/dev/null | tr -d '\r' | tail -1 | awk -F': ' '{print $2}')
W=$(echo "$size" | cut -dx -f1); H=$(echo "$size" | cut -dx -f2)
W=${W:-728}; H=${H:-1578}

tap() { adb shell input tap "$1" "$2" >/dev/null 2>&1; }
swipe_up() { adb shell input swipe $((W/2)) $((H*78/100)) $((W/2)) $((H*42/100)) 300 >/dev/null 2>&1; }

for n in 1 2 3; do
  APK="$APKDIR/nav$n.apk"
  echo "=== النسخة $n"
  ls -la "$APK" || { echo "APK MISSING $APK"; exit 1; }
  adb install -r -d "$APK" 2>&1 | tail -1
  adb shell am force-stop com.wared.app >/dev/null 2>&1
  adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
  sleep 12
  # لو ظهرت شاشة الترحيب في أي نسخة: تخطي
  adb shell input tap $((W*10/100)) $((H*9/100)) >/dev/null 2>&1
  sleep 2

  adb shell rm -f "/sdcard/nav$n.mp4" >/dev/null 2>&1
  # من غير --size: التسجيل بمقاس الشاشة الأصلي وبعدين بنصغّره.
  # تحديد مقاس غريب كان بيوقّع مشغّل الفيديو على المحاكي.
  adb shell "screenrecord --time-limit 9 --bit-rate 6000000 /sdcard/nav$n.mp4 >/dev/null 2>&1 &"
  sleep 2
  if ! adb get-state >/dev/null 2>&1; then echo "DEVICE-LOST-BEFORE-RECORD $n"; exit 1; fi
  # تنقل بين التابات: الفواتير ← الأصناف ← التقارير ← الرئيسية، مع تمرير خفيف
  tap $((W*30/100)) $((H-64))
  sleep 2
  tap $((W*68/100)) $((H-64))
  sleep 2
  tap $((W*88/100)) $((H-64))
  sleep 1
  swipe_up
  sleep 1
  tap $((W*12/100)) $((H-64))
  sleep 2
  adb shell pkill -INT screenrecord >/dev/null 2>&1 || true
  sleep 3
  if ! adb get-state >/dev/null 2>&1; then echo "DEVICE-LOST-AFTER-RECORD $n"; exit 1; fi
  adb pull "/sdcard/nav$n.mp4" "$OUT/$n.mp4" 2>&1 | tail -1
  ls -la "$OUT/$n.mp4" 2>/dev/null || echo "NO VIDEO $n"
done

echo "NAV-GLASS-DONE"
ls -la "$OUT"
