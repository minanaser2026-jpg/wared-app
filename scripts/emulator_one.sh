#!/usr/bin/env bash
# يشغّل ملف اختبار واحد على المحاكي: بناء → تثبيت → فتح التطبيق → صورة → اختبار الملف.
# الاستخدام: bash scripts/emulator_one.sh 01_setup
set +e
T="$1"
if [ -z "$T" ]; then echo "usage: emulator_one.sh <test-name>"; exit 2; fi
mkdir -p screenshots

echo "=== [$T] انتظار المحاكي"
adb wait-for-device
timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
if [ $? -ne 0 ]; then echo "[$T] boot timeout"; adb devices; exit 1; fi
adb devices
flutter devices
# القاذف (launcher) بيعلّق على المحاكي البطيء ويطلع ANR dialog فوق التطبيق
adb shell am force-stop com.google.android.apps.nexuslauncher 2>/dev/null
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

adb logcat -c
adb logcat > "logcat-$T.txt" 2>&1 &
LOGCAT_PID=$!

echo "=== [$T] بناء وتثبيت"
timeout 8m flutter build apk --debug
timeout 4m adb install -r build/app/outputs/flutter-apk/app-debug.apk
timeout 2m adb shell am start -n com.wared.app/.MainActivity
sleep 20
adb exec-out screencap -p > "screenshots/${T}_launch.png"
adb shell pidof com.wared.app || echo "[$T] APP PROCESS NOT RUNNING"
adb logcat -d > "logcat-$T-launch.txt"
grep -iE "AndroidRuntime|FATAL|E/flutter" "logcat-$T-launch.txt" | tail -30
# صورة أيقونة التطبيق على شاشة الجهاز (اللانشر) — بعد التثبيت
# كاش أيقونات اللانشر بيعرض الشكل القديم: نمسح بيانات اللانشر ونعيد التثبيت في جلسة نظيفة
adb uninstall com.wared.app >/dev/null 2>&1
adb install -r build/app/outputs/flutter-apk/app-debug.apk >/dev/null 2>&1
adb shell pm clear com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
sleep 2
adb shell input keyevent KEYCODE_HOME 2>/dev/null
sleep 5
adb exec-out screencap -p > "screenshots/${T}_launcher_icon.png" 2>/dev/null
adb shell input swipe 540 2100 540 700 300 2>/dev/null
sleep 2
adb exec-out screencap -p > "screenshots/${T}_app_drawer.png" 2>/dev/null

adb shell am force-stop com.wared.app

echo "=== [$T] تشغيل الاختبار"
# تصوير دوري من بره التطبيق: صورة كل ٣ ثواني — مضمونة ومش محتاجة أي كود جوه التطبيق
rm -f /tmp/stop_cap
(
  i=0
  while [ ! -f /tmp/stop_cap ] && [ "$i" -lt 240 ]; do
    i=$((i+1))
    adb exec-out screencap -p > "screenshots/${T}_seq_$(printf %03d "$i").png" 2>/dev/null
    sleep 3
  done
) &
CAPPER=$!
timeout 12m flutter test "integration_test/${T}_test.dart" -d emulator-5554
RC=$?
touch /tmp/stop_cap
kill $CAPPER 2>/dev/null
if [ "$T" = "03_invoice" ]; then
  # flutter test بيعمل uninstall للتطبيق في الآخر، فالمسار بيبني نسخة WALK ويثبتها بنفسه
  echo "=== [$T] بناء نسخة المسار (WALK) وتثبيتها"
  timeout 8m flutter build apk --debug --dart-define=WALK=true
  echo "=== [$T] مسار الدفعة والإرجاع بإيد adb"
  bash scripts/payment_walk.sh
fi
echo "صور: $(ls screenshots/${T}_seq_*.png 2>/dev/null | wc -l)"
echo "RESULT $T exit=$RC"

kill $LOGCAT_PID 2>/dev/null
adb logcat -d > "logcat-$T.txt" 2>/dev/null
exit $RC
