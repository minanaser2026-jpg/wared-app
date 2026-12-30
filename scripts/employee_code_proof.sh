#!/usr/bin/env bash
# إثبات كود الموظف: بنعمل كود من شيت الموظف، وبعدين ندخل بيه من شاشة الكود.
set -u
mkdir -p screenshots
adb shell cmd uimode night yes || true
sleep 2
flutter drive --dart-define=WALK=true \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/employee_code_test.dart \
  -d emulator-5554 --timeout 900 > /tmp/empcode.log 2>&1 &
DPID=$!
for _ in $(seq 1 450); do
  if grep -q 'LOGIN-DONE' /tmp/empcode.log 2>/dev/null; then break; fi
  if ! kill -0 "$DPID" 2>/dev/null; then break; fi
  sleep 2
done
sleep 2
adb exec-out screencap -p > screenshots/ec_native_last.png || true
wait "$DPID" || true
tail -80 /tmp/empcode.log || true
grep -q 'LOGIN-DONE' /tmp/empcode.log || { echo 'EMPCODE-NOT-DONE'; exit 1; }
