#!/usr/bin/env bash
# صور شاشات «عن التطبيق» و«الاشتراك» من التطبيق نفسه على محاكي حقيقي.
# الاختبار بيسيب الشاشة ظاهرة ~18 ثانية، واللوب هنا بيلتقط كل ثانيتين.
set +e
mkdir -p screenshots

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
if [ $? -ne 0 ]; then echo "boot timeout"; adb devices; fi
adb devices
flutter devices

# نوافذ ANR بتغطي التطبيق وتمنع اللمس
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

echo "=== تصوير دوري من بره التطبيق"
rm -f /tmp/stop_cap
(
  i=0
  while [ ! -f /tmp/stop_cap ] && [ "$i" -lt 420 ]; do
    i=$((i+1))
    if adb exec-out screencap -p > /tmp/shot_tmp.png 2>/dev/null; then
      SZ=$(stat -c%s /tmp/shot_tmp.png 2>/dev/null || echo 0)
      if [ "$SZ" -gt 2000 ]; then cp /tmp/shot_tmp.png "screenshots/extra_$(printf %03d "$i").png"; fi
    fi
    # صور التطبيق نفسه: بتتسحب أول ما تتكتب، لأن flutter test بيشيل التطبيق في الآخر
    for f in $(adb exec-out run-as com.wared.app ls files/shots 2>/dev/null | tr -d '\r'); do
      case "$f" in
        *.png) [ -f "screenshots/$f" ] || adb exec-out run-as com.wared.app cat "files/shots/$f" > "screenshots/$f" 2>/dev/null ;;
      esac
    done
    sleep 2
  done
) &
CAPPER=$!

adb shell dumpsys gfxinfo com.wared.app reset >/dev/null 2>&1 || true
adb logcat -c >/dev/null 2>&1 || true
echo "=== تشغيل اختبار الشاشات الإضافية"
timeout 14m flutter test integration_test/screens_extra_test.dart -d emulator-5554 2>&1 | tee ui_test.log
RC=$?
touch /tmp/stop_cap
kill $CAPPER 2>/dev/null
grep -a 'SHOT\|Exception\|reason:' ui_test.log | head -40 || true
adb shell dumpsys gfxinfo com.wared.app > gfxinfo.txt 2>/dev/null || true
adb logcat -d > logcat.txt 2>/dev/null || true
echo "=== سحب الصور من داخل التطبيق"
NAMES=$(adb exec-out run-as com.wared.app ls files/shots 2>/dev/null | tr -d '\r')
echo "ملفات على الجهاز: $(echo "$NAMES" | grep -c png)"
for f in $NAMES; do
  case "$f" in
    *.png) adb exec-out run-as com.wared.app cat "files/shots/$f" > "screenshots/$f" 2>/dev/null ;;
  esac
done
echo "SCREENS=$(ls screenshots/*.png 2>/dev/null | wc -l)"
echo "$RC" > screens_extra_rc.txt
echo "EXTRA-EXIT=$RC" | tee -a ui_test.log
exit $RC
