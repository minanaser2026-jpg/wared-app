#!/usr/bin/env bash
# يشغّل التطبيق على المحاكي، يتأكد إنه بيفتح فعلاً، وياخد صورة من الجهاز،
# وبعدها يشغّل ملفات الاختبار الأربعة كل واحد لوحده.
set +e
# إخفاء نوافذ ANR/الانهيار: نافذة «Pixel Launcher isn't responding» كانت بتمنع
# كل اللمسات في الرن السابق (كل خطوة كانت بترجع FAIL وSCREEN-NOW = نفس النافذة).
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots

adb wait-for-device
echo "waiting for sys.boot_completed"
timeout 300 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
if [ $? -ne 0 ]; then echo "boot timeout"; adb devices; exit 1; fi

adb devices
flutter devices

adb logcat -c
adb logcat > logcat.txt 2>&1 &
LOGCAT_PID=$!

echo "=== 1) هل التطبيق نفسه بيشتغل على المحاكي؟"
timeout 12m flutter build apk --debug
timeout 5m adb install -r build/app/outputs/flutter-apk/app-debug.apk
timeout 2m adb shell am start -n com.wared.app/.MainActivity
sleep 25
adb exec-out screencap -p > screenshots/00_app_launch.png
adb shell dumpsys activity activities | grep -i "topResumedActivity" | head -3
adb shell pidof com.wared.app || echo "APP PROCESS NOT RUNNING"
adb logcat -d > logcat_after_launch.txt
grep -iE "AndroidRuntime|FATAL|E/flutter" logcat_after_launch.txt | tail -40
adb shell am force-stop com.wared.app

echo "=== 2) الاختبارات الأربعة"
FAILED=0
for T in 01_setup 02_catalog 03_invoice 04_ops; do
  echo "=== ملف $T"
  timeout 5m flutter test "integration_test/${T}_test.dart" -d emulator-5554
  RC=$?
  echo "RESULT $T exit=$RC"
  if [ "$RC" != "0" ]; then FAILED=$((FAILED + 1)); fi
done

kill $LOGCAT_PID 2>/dev/null
adb logcat -d > logcat_test.txt
echo "ملفات فشلت: $FAILED من 4"
exit $FAILED
