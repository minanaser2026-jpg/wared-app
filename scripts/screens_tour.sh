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

timeout 18m flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/screens_tour_test.dart \
  -d emulator-5554 2>&1 | tee tour-log.txt
echo "TOUR exit=$?"
ls -la screenshots | head -60
