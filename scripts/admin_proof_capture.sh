#!/usr/bin/env bash
# إثبات الإدارة: بنشغّل الاختبار في الخلفية وبناخد كمان تصوير شاشة جهاز حقيقي
# (adb screencap) في آخر الشاشة، عشان يبان اللي النظام نفسه بيرسمه تحت التطبيق.
set -u
mkdir -p screenshots
flutter drive --dart-define=WALK=true \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/admin_flow_test.dart \
  -d emulator-5554 --timeout 1200 > /tmp/admin.log 2>&1 &
DPID=$!
FOUND=0
for _ in $(seq 1 600); do
  if grep -q 'HOLD-FOR-CAPTURE' /tmp/admin.log 2>/dev/null; then FOUND=1; break; fi
  if ! kill -0 "$DPID" 2>/dev/null; then break; fi
  sleep 2
done
echo "HOLD-FOUND=$FOUND"
if [ "$FOUND" = "1" ]; then
  sleep 3
  adb exec-out screencap -p > screenshots/ad_native_1.png || true
  sleep 5
  adb exec-out screencap -p > screenshots/ad_native_2.png || true
fi
wait "$DPID" || true
tail -80 /tmp/admin.log || true
grep -q 'ADMIN-DONE' /tmp/admin.log || { echo 'ADMIN-NOT-DONE'; exit 1; }
