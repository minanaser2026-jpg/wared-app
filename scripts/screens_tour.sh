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

mkdir -p screenshots
adb logcat -c 2>/dev/null
DONE=/tmp/shots_done.txt
: > "$DONE"

# مصوّر بالخارج: بيقرا سطر SHOT> من اللوج ويصوّر الشاشة فورًا بـscreencap
(
  for _ in $(seq 1 4000); do
    adb logcat -d -s flutter:I 2>/dev/null | grep -o 'SHOT> [A-Za-z0-9_]*' | awk '{print $2}' | sort -u > /tmp/shots_seen.txt
    while read -r name; do
      [ -z "$name" ] && continue
      grep -qx "$name" "$DONE" && continue
      adb exec-out screencap -p > "screenshots/$name.png" 2>/dev/null
      if [ -s "screenshots/$name.png" ]; then echo "$name" >> "$DONE"; echo "CAPTURED> $name"; fi
    done < /tmp/shots_seen.txt
    sleep 0.4
  done
) &
CAPPER=$!

timeout 18m flutter test integration_test/screens_tour_test.dart -d emulator-5554 2>&1 | tee tour-log.txt
RC=$?
kill $CAPPER 2>/dev/null
echo "TOUR exit=$RC"
echo "صور اتسحبت: $(ls screenshots/*.png 2>/dev/null | wc -l)"
mkdir -p screenshots
if [ -d /tmp/pulled/shots ]; then cp /tmp/pulled/shots/*.png screenshots/ 2>/dev/null; fi
echo "صور اتسحبت: $(ls screenshots | wc -l)"
ls -la screenshots | head -80
