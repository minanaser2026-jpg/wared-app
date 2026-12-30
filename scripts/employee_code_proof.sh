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

# الصور بتتاخد من برّه: كل ما الاختبار يطبع SHOT> بنصوّر الشاشة بـ adb.
(
  seen=""
  for _ in $(seq 1 600); do
    if [ -f /tmp/empcode.log ]; then
      for n in $(grep -o 'SHOT> [A-Za-z0-9_]*' /tmp/empcode.log 2>/dev/null | awk '{print $2}'); do
        case " $seen " in *" $n "*) continue;; esac
        seen="$seen $n"
        sleep 1
        adb exec-out screencap -p > "screenshots/$n.png" 2>/dev/null || true
        echo "SHOT-TAKEN> $n"
      done
    fi
    kill -0 "$DPID" 2>/dev/null || break
    sleep 1
  done
) &
SHOTPID=$!
for _ in $(seq 1 450); do
  if grep -q 'LOGIN-DONE' /tmp/empcode.log 2>/dev/null; then break; fi
  if ! kill -0 "$DPID" 2>/dev/null; then break; fi
  sleep 2
done
sleep 2
adb exec-out screencap -p > screenshots/ec_native_last.png || true
wait "$DPID" || true
kill "$SHOTPID" 2>/dev/null || true
ls -la screenshots/ || true
tail -80 /tmp/empcode.log || true
grep -q 'LOGIN-DONE' /tmp/empcode.log || { echo 'EMPCODE-NOT-DONE'; exit 1; }
# أي فشل في الاختبار نفسه (مش بس غياب العلامة) لازم يسقّط التشغيل.
if grep -q 'Some tests failed' /tmp/empcode.log; then echo 'EMPCODE-TEST-FAILED'; exit 1; fi
