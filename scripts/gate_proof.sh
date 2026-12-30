#!/usr/bin/env bash
set -u
mkdir -p screenshots
adb shell cmd uimode night yes || true
sleep 2
flutter drive --dart-define=WALK=true \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/gate_test.dart \
  -d emulator-5554 --timeout 900 > /tmp/gate.log 2>&1 &
DPID=$!
for _ in $(seq 1 400); do
  if grep -q 'GATE-READY' /tmp/gate.log 2>/dev/null; then break; fi
  if ! kill -0 "$DPID" 2>/dev/null; then break; fi
  sleep 2
done
sleep 3
adb exec-out screencap -p > screenshots/gt_native_gate.png || true
wait "$DPID" || true
tail -60 /tmp/gate.log || true
grep -q 'GATE-DONE' /tmp/gate.log || { echo 'GATE-NOT-DONE'; exit 1; }
