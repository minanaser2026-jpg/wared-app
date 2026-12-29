#!/usr/bin/env bash
# إثبات اختيار حساب جوجل: بنشغّل الاختبار في الخلفية، وبنجرّ تصوير شاشة الجهاز
# أول ما الاختبار يضغط على زرار جوجل، عشان نلقط واجهة جوجل نفسها (نافذة نظام).
set -u
mkdir -p screenshots
flutter drive --dart-define=WALK=true \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/google_picker_test.dart \
  -d emulator-5554 --timeout 900 > /tmp/drive.log 2>&1 &
DPID=$!
FOUND=0
for _ in $(seq 1 600); do
  if grep -q 'TAPPED-GOOGLE' /tmp/drive.log 2>/dev/null; then FOUND=1; break; fi
  if ! kill -0 "$DPID" 2>/dev/null; then break; fi
  sleep 2
done
echo "TAPPED-FOUND=$FOUND"
if [ "$FOUND" = "1" ]; then
  sleep 6
  adb exec-out screencap -p > screenshots/gp_native_1.png || true
  sleep 6
  adb exec-out screencap -p > screenshots/gp_native_2.png || true
  sleep 5
  adb exec-out screencap -p > screenshots/gp_native_3.png || true
else
  adb exec-out screencap -p > screenshots/gp_native_last.png || true
fi
wait "$DPID" || true
tail -120 /tmp/drive.log || true
grep -q 'GACC-DONE' /tmp/drive.log || { echo 'GACC-NOT-DONE'; exit 1; }
