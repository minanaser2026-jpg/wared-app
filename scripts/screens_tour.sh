#!/usr/bin/env bash
# جولة صور على المحاكي: flutter drive بيكتب كل screenshot في screenshots/
set +e
mkdir -p screenshots
adb wait-for-device
timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb devices
flutter devices
adb shell am force-stop com.google.android.apps.nexuslauncher 2>/dev/null
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

mkdir -p /tmp/pulled
timeout 16m flutter test integration_test/screens_tour_test.dart -d emulator-5554 2>&1 | tee tour-log.txt
RC=$?
echo "TOUR exit=$RC"

# سحب الصور من مساحة التطبيق (run-as بيشتغل على build debug)
adb exec-out run-as com.wared.app tar -c files/shots > /tmp/shots.tar 2>/dev/null
tar -xf /tmp/shots.tar -C /tmp/pulled 2>/dev/null || true
adb exec-out run-as com.wared.app ls files/shots 2>/dev/null | head -60
mkdir -p screenshots
if [ -d /tmp/pulled/shots ]; then cp /tmp/pulled/shots/*.png screenshots/ 2>/dev/null; fi
echo "صور اتسحبت: $(ls screenshots | wc -l)"
ls -la screenshots | head -80
