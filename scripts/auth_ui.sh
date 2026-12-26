#!/usr/bin/env bash
# مسار حذف الحساب من الواجهة الحقيقية: إنشاء حساب من شاشة المزامنة، ثم حذفه من
# الإعدادات، مع صور شاشة متتابعة. الحساب بيتأكد من برّه بأوراكل فايربيز.
set +e
mkdir -p screenshots

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
if [ $? -ne 0 ]; then echo "boot timeout"; adb devices; fi
adb devices
flutter devices

adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell pm grant com.wared.app android.permission.POST_NOTIFICATIONS >/dev/null 2>&1 || true
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

adb logcat -c
adb logcat > logcat.txt 2>&1 &
LOGCAT_PID=$!

echo "=== تصوير دوري من بره التطبيق"
rm -f /tmp/stop_cap
(
  i=0
  while [ ! -f /tmp/stop_cap ] && [ "$i" -lt 420 ]; do
    i=$((i+1))
    if adb exec-out screencap -p > /tmp/shot_tmp.png 2>/dev/null; then
      SZ=$(stat -c%s /tmp/shot_tmp.png 2>/dev/null || echo 0)
      if [ "$SZ" -gt 2000 ]; then cp /tmp/shot_tmp.png "screenshots/ui_$(printf %03d "$i").png"; fi
    fi
    sleep 2
  done
) &
CAPPER=$!

echo "=== تشغيل اختبار حذف الحساب من الواجهة"
timeout 16m flutter test integration_test/delete_account_ui_test.dart -d emulator-5554 2>&1 | tee ui_test.log
RC=$?
touch /tmp/stop_cap
kill $CAPPER 2>/dev/null
kill $LOGCAT_PID 2>/dev/null

adb logcat -d > logcat.txt 2>/dev/null || true
grep -a 'UI-TEST\|UI-SIGNUP\|UI-DELETE\|UI-SCREEN-TEXTS\|Exception\|reason:' ui_test.log | head -40 || true
echo "SCREENS=$(ls screenshots/*.png 2>/dev/null | wc -l)"
echo "UI-TEST-EXIT=$RC"
exit $RC
