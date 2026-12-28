#!/usr/bin/env bash
# إثبات الموردين على جهاز حقيقي: اختبار تكامل جوه التطبيق نفسه (نفس قاعدة
# البيانات ونفس المزامنة)، وبعد ما يسجّل المورد بناخد صورة من الشاشة.
set -u
WANT_SIZE="${1:-728x1578}"
WANT_DPI="${2:-320}"
MODE="${3:-threebutton}"
OUT="${4:-screenshots}"

mkdir -p "$OUT"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put global window_animation_scale 0 >/dev/null 2>&1
adb shell settings put global transition_animation_scale 0 >/dev/null 2>&1
adb shell settings put global animator_duration_scale 0 >/dev/null 2>&1

echo "=== مقاس الشاشة ووضع الأزرار"
adb shell wm size "$WANT_SIZE" >/dev/null 2>&1
adb shell wm density "$WANT_DPI" >/dev/null 2>&1
if [ "$MODE" = "threebutton" ]; then
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
else
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1
fi
sleep 3
echo "MODE=$MODE SIZE=$(adb shell wm size | tr -d '\r' | tr '\n' ' ')"

echo "=== تشغيل اختبار التكامل"
adb logcat -c >/dev/null 2>&1
flutter test integration_test/suppliers_flow_test.dart -d emulator-5554 -r expanded > "$OUT/integration.log" 2>&1 &
TESTPID=$!

# بنستنى علامة الحفظ في لوج التطبيق، وبعدها بنصوّر الشاشة
MARK=""
# العلامة بتتطبع من الاختبار نفسه، فبنقراها من ملف نتيجته (اللوج على الجهاز
# مش بيشوفها لأن الاختبار بيشتغل جوه نفس العملية).
for i in $(seq 1 130); do
  MARK=$(grep -m1 'SUPPLIER-SAVED-ON-DEVICE' "$OUT/integration.log" 2>/dev/null | tr -d '\r')
  if [ -z "$MARK" ]; then
    MARK=$(adb logcat -d 2>/dev/null | grep -m1 'SUPPLIER-SAVED-ON-DEVICE' | tr -d '\r')
  fi
  [ -n "$MARK" ] && break
  sleep 5
done

if [ -n "$MARK" ]; then
  echo "MARKER: $MARK"
  sleep 2
  adb exec-out screencap -p > "$OUT/restore_03_supplier_saved.png" 2>/dev/null
  echo "SHOT saved -> $OUT/restore_03_supplier_saved.png"
else
  echo "MARKER: MISSING"
fi

wait $TESTPID
RC=$?
echo "=== نتيجة اختبار التكامل: $RC"
tail -40 "$OUT/integration.log"
if [ -n "$MARK" ] && [ "$RC" = "0" ]; then
  echo "SUPPLIERS-PROOF-OK"
  exit 0
fi
echo "SUPPLIERS-PROOF-FAILED"
exit 1
