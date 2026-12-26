#!/usr/bin/env bash
# جولة صور على المحاكي: التطبيق بيصوّر نفسه (RepaintBoundary) وبيحفظ الصور في
# files/shots، والسكربت بيسحبها أول ما تتكتب — لأن flutter test بيشيل التطبيق
# في الآخر فتضيع الملفات. الرئيسية وحدها بتتصوّر من الجهاز (تصويرها من جوّه
# التطبيق بيوقّع العملية على المحاكي).
set +e
mkdir -p screenshots receipts

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb devices
flutter devices

adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

adb shell run-as com.wared.app rm -rf files/shots 2>/dev/null

# سحب مستمر: صور التطبيق وأوامر الطابعة
rm -f /tmp/stop_pull
(
  while [ ! -f /tmp/stop_pull ]; do
    for f in $(adb exec-out run-as com.wared.app ls files/shots 2>/dev/null | tr -d '\r'); do
      case "$f" in
        *.png) [ -f "screenshots/$f" ] || adb exec-out run-as com.wared.app cat "files/shots/$f" > "screenshots/$f" 2>/dev/null ;;
      esac
    done
    for f in $(adb exec-out run-as com.wared.app ls app_flutter 2>/dev/null | tr -d '\r'); do
      case "$f" in
        wared-receipt-*) [ -f "receipts/$f" ] || adb exec-out run-as com.wared.app cat "app_flutter/$f" > "receipts/$f" 2>/dev/null ;;
      esac
    done
    sleep 4
  done
) &
PULL=$!

echo "=== تشغيل الجولة"
timeout 20m flutter test --dart-define=WALK=true integration_test/screens_tour_test.dart -d emulator-5554 2>&1 | tee tour-log.txt
RC=$?

touch /tmp/stop_pull
kill $PULL 2>/dev/null
sleep 1

# سحبة أخيرة بعد ما الاختبار يخلص (قبل ما التطبيق يتشال)
for f in $(adb exec-out run-as com.wared.app ls files/shots 2>/dev/null | tr -d '\r'); do
  case "$f" in
    *.png) [ -f "screenshots/$f" ] || adb exec-out run-as com.wared.app cat "files/shots/$f" > "screenshots/$f" 2>/dev/null ;;
  esac
done
for f in $(adb exec-out run-as com.wared.app ls app_flutter 2>/dev/null | tr -d '\r'); do
  case "$f" in
    wared-receipt-*) [ -f "receipts/$f" ] || adb exec-out run-as com.wared.app cat "app_flutter/$f" > "receipts/$f" 2>/dev/null ;;
  esac
done

echo "TOUR exit=$RC"
echo "صور: $(ls screenshots/*.png 2>/dev/null | wc -l)"
echo "ملفات طابعة: $(ls receipts/* 2>/dev/null | wc -l)"
ls screenshots | head -60
ls -la receipts | head
