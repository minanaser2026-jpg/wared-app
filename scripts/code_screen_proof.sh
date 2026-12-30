#!/usr/bin/env bash
# إثبات شاشة الكود: بنشغّل الاختبار في الخلفية، وبنصوّر شاشة الجهاز وقت ما
# كيبورد الموبايل مفتوح، وبنبعت أمر اللصق الحقيقي (KEYCODE_PASTE) في اللحظة
# اللي الاختبار بيستنى فيها.
set -u
MODE="${1:-dark}"
mkdir -p screenshots
if [ "$MODE" = "dark" ]; then adb shell cmd uimode night yes || true; else adb shell cmd uimode night no || true; fi
sleep 2
flutter drive --dart-define=WALK=true \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/code_screen_test.dart \
  -d emulator-5554 --timeout 900 > "/tmp/code_$MODE.log" 2>&1 &
DPID=$!
LOG="/tmp/code_$MODE.log"

wait_for() {
  local pat="$1" tries="${2:-600}"
  for _ in $(seq 1 "$tries"); do
    if grep -q "$pat" "$LOG" 2>/dev/null; then return 0; fi
    if ! kill -0 "$DPID" 2>/dev/null; then return 1; fi
    sleep 2
  done
  return 1
}

if wait_for 'CODE-READY' 300; then
  sleep 4
  adb exec-out screencap -p > "screenshots/cs_native_${MODE}_1.png" || true
  sleep 3
  adb exec-out screencap -p > "screenshots/cs_native_${MODE}_2.png" || true
fi

if wait_for 'READY-PASTE' 240; then
  sleep 3
  adb shell input keyevent 279 || true   # KEYCODE_PASTE
  sleep 2
  adb shell input keyevent 279 || true
  sleep 3
  adb exec-out screencap -p > "screenshots/cs_native_${MODE}_paste.png" || true
fi

wait "$DPID" || true
tail -80 "$LOG" || true
grep -q 'CODE-DONE' "$LOG" || { echo 'CODE-NOT-DONE'; exit 1; }
