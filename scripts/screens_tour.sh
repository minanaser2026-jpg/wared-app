#!/usr/bin/env bash
# جولة صور على المحاكي: flutter drive بيكتب كل screenshot في screenshots/
set +e
# إخفاء نوافذ ANR/الانهيار: نافذة «Pixel Launcher isn't responding» كانت بتمنع
# كل اللمسات في الرن السابق (كل خطوة كانت بترجع FAIL وSCREEN-NOW = نفس النافذة).
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots
adb wait-for-device
timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb devices
flutter devices
adb shell am force-stop com.google.android.apps.nexuslauncher 2>/dev/null
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

mkdir -p screenshots
adb shell run-as com.wared.app rm -rf files/shots 2>/dev/null

# تصوير الجهاز كل ثانيتين، واللوج بيتسجّل بتوقيت عشان نربط كل صورة بالشاشة اللي كانت مفتوحة
rm -f /tmp/stop_cap
(
  i=0
  while [ ! -f /tmp/stop_cap ] && [ "$i" -lt 900 ]; do
    i=$((i+1))
    if adb exec-out screencap -p > /tmp/shot_tmp.png 2>/dev/null; then
      SZ=$(stat -c%s /tmp/shot_tmp.png 2>/dev/null || echo 0)
      if [ "$SZ" -gt 2000 ]; then cp /tmp/shot_tmp.png "screenshots/frame_$(date +%H%M%S)_$(printf %03d "$i").png"; fi
    fi
    sleep 2
  done
) &
CAPPER=$!

timeout 18m flutter test --dart-define=WALK=true integration_test/screens_tour_test.dart -d emulator-5554 2>&1 | python3 -u -c "import sys,time\nfor l in sys.stdin: sys.stdout.write(time.strftime('%H:%M:%S ')+l); sys.stdout.flush()" | tee tour-log.txt
RC=$?
touch /tmp/stop_cap
kill $CAPPER 2>/dev/null
echo "TOUR exit=$RC"
NAMES=$(adb exec-out run-as com.wared.app ls files/shots 2>/dev/null | tr -d '\r')
echo "ملفات على الجهاز: $(echo "$NAMES" | grep -c png)"
for f in $NAMES; do
  case "$f" in
    *.png) adb exec-out run-as com.wared.app cat "files/shots/$f" > "screenshots/$f" 2>/dev/null ;;
  esac
done
echo "=== سحب أوامر الطابعة (نسخة الفحص)"
mkdir -p receipts
for f in $(adb exec-out run-as com.wared.app ls app_flutter 2>/dev/null | tr -d '\r'); do
  case "$f" in
    wared-receipt-*) adb exec-out run-as com.wared.app cat "app_flutter/$f" > "receipts/$f" 2>/dev/null ;;
  esac
done
ls -la receipts 2>/dev/null | head
echo "صور اتسحبت: $(ls screenshots/*.png 2>/dev/null | wc -l)"
mkdir -p screenshots
if [ -d /tmp/pulled/shots ]; then cp /tmp/pulled/shots/*.png screenshots/ 2>/dev/null; fi
echo "صور اتسحبت: $(ls screenshots | wc -l)"
ls -la screenshots | head -80
