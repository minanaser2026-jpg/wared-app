#!/usr/bin/env bash
# فحص نسخة الريليز المصغّرة (R8 + تعتيم) على محاكي حقيقي.
set +e
# إخفاء نوافذ ANR/الانهيار: نافذة «Pixel Launcher isn't responding» كانت بتمنع
# كل اللمسات في الرن السابق (كل خطوة كانت بترجع FAIL وSCREEN-NOW = نفس النافذة).
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots
adb wait-for-device
timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell am force-stop com.google.android.apps.nexuslauncher 2>/dev/null
adb shell settings put global window_animation_scale 0 2>/dev/null
adb shell settings put global transition_animation_scale 0 2>/dev/null
adb shell settings put global animator_duration_scale 0 2>/dev/null

echo "=== الـAPK اللي هيتثبت (نفس نسخة التسليم)"
APK=build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
[ -f "$APK" ] || APK=$(ls build/app/outputs/flutter-apk/*arm64*.apk 2>/dev/null | head -1)
[ -f "$APK" ] || APK=$(ls ./*arm64*.apk 2>/dev/null | head -1)
[ -f "$APK" ] || APK=$(find . -name "*arm64*release*.apk" 2>/dev/null | head -1)
echo "APK: $APK  bytes=$(stat -c%s "$APK" 2>/dev/null)"
ls -la build/app/outputs/flutter-apk/ 2>/dev/null

adb logcat -c
adb logcat > release-logcat.txt 2>&1 &
LOGCAT_PID=$!

echo "=== تثبيت"
adb install -r "$APK"
adb shell am start -n com.wared.app/.MainActivity
sleep 25
adb exec-out screencap -p > screenshots/rel_01_launch.png
echo "FOCUS: $(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)"
adb shell uiautomator dump /sdcard/r.xml >/dev/null 2>&1; adb exec-out cat /sdcard/r.xml > /tmp/r.xml 2>/dev/null
echo "TEXTS: $(python3 - <<'PY'
import xml.etree.ElementTree as ET
try:
    t=ET.parse('/tmp/r.xml')
except Exception:
    print('NO-DUMP'); raise SystemExit
v=[]
for n in t.iter('node'):
    s=((n.get('text') or '').strip() or (n.get('content-desc') or '').strip())
    if s: v.append(s)
print(' | '.join(v)[:600])
PY
)"
echo "CRASHES: $(grep -acE 'FATAL EXCEPTION|AndroidRuntime.*com.wared' release-logcat.txt)"
echo "FLUTTER-ERRORS: $(grep -ac 'FLUTTER-ERROR' release-logcat.txt)"
grep -aE 'FATAL EXCEPTION|AndroidRuntime' release-logcat.txt | head -10

# شاشة المشتريات — المكان اللي كان بيطلع أبيض
adb shell input tap 247 207
sleep 3
adb shell uiautomator dump /sdcard/r.xml >/dev/null 2>&1; adb exec-out cat /sdcard/r.xml > /tmp/r.xml 2>/dev/null
C=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
try: t=ET.parse('/tmp/r.xml')
except Exception: raise SystemExit(1)
for n in t.iter('node'):
    s=((n.get('text') or '').strip())
    if s=='المشتريات':
        b=[int(x) for x in re.findall(r'\d+', n.get('bounds') or '')]
        if len(b)==4: print((b[0]+b[2])//2, (b[1]+b[3])//2); break
PY
)
if [ -n "$C" ]; then adb shell input tap $C; sleep 4; else echo "MISS المشتريات"; fi
adb exec-out screencap -p > screenshots/rel_02_purchases.png
echo "PURCHASES: $(adb shell uiautomator dump /sdcard/r.xml >/dev/null 2>&1; adb exec-out cat /sdcard/r.xml 2>/dev/null | grep -o 'text="[^"]*"' | head -12 | tr '\n' ' ')"
adb shell input tap 540 2216
sleep 5
adb exec-out screencap -p > screenshots/rel_03_new_purchase.png
echo "NEW-PURCHASE: $(adb shell uiautomator dump /sdcard/r.xml >/dev/null 2>&1; adb exec-out cat /sdcard/r.xml 2>/dev/null | grep -o 'text="[^"]*"' | head -12 | tr '\n' ' ')"
echo "FLUTTER-ERRORS-2: $(grep -ac 'FLUTTER-ERROR' release-logcat.txt)"
grep -a 'FLUTTER-ERROR' release-logcat.txt | tail -5
kill $LOGCAT_PID 2>/dev/null
echo "صور: $(ls screenshots/*.png 2>/dev/null | wc -l)"
