#!/usr/bin/env bash
# إثبات إن شعار المحل بيُختار فعلاً: صورة حقيقية في معرض الجهاز، لمسة على المربع،
# اختيار الصورة من منتقي النظام، وبعدها صورة للشاشة وفيها الشعار.
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/logo_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  for _i in 1 2 3; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q "<hierarchy" /tmp/ui.xml 2>/dev/null; then return 0; fi
    sleep 1
  done
  echo "DUMP-FAIL"
  return 1
}

center_of() {
  python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
want = sys.argv[1].strip()
BIDI = dict.fromkeys(map(ord, '\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'), None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
nodes = list(t.iter('node'))
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
def out(n):
    b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
for n in nodes:
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want):
        out(n); raise SystemExit(0)
for n in nodes:
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))):
        out(n); raise SystemExit(0)
raise SystemExit(1)
PY
}

texts() {
  dump
  python3 - <<'PY'
import xml.etree.ElementTree as ET
BIDI = dict.fromkeys(map(ord, '\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'), None)
try: t = ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
v = []
for n in t.iter('node'):
    s = ((n.get('text') or '').strip() or (n.get('content-desc') or '').strip()).translate(BIDI).strip()
    if s: v.append(s)
print(' | '.join(v))
PY
}

tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    sleep 2
  done
  echo "FAIL «$label»"
  return 1
}


# لمسة على نسبة من الشاشة (منتقي الصور ملهوش نصوص، فبنلمس مكان الصورة نفسه)
tap_frac() {
  local fx="$1" fy="$2"
  local size w h
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  local x=$(( ${w%.*} * fx / 100 )) y=$(( ${h%.*} * fy / 100 ))
  echo "TAP frac($fx,$fy) -> $x $y"
  adb shell input tap "$x" "$y"
  sleep 2
}

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

echo "=== صورة حقيقية في معرض الجهاز"
adb push assets/test/logo_source.png /sdcard/Pictures/logo_source.png >/dev/null 2>&1
adb shell content insert --uri content://media/external/images/media \
  --bind _data:s:/sdcard/Pictures/logo_source.png --bind mime_type:s:image/png >/dev/null 2>&1
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/logo_source.png >/dev/null 2>&1
echo "ملفات المعرض: $(adb shell ls /sdcard/Pictures 2>/dev/null | tr -d '\r' | tr '\n' ' ')"

echo "=== تثبيت النسخة"
APK=build/app/outputs/flutter-apk/app-x86_64-release.apk
ls -la "$APK" || { echo "APK MISSING: $APK"; ls -R build | head -20; }
adb install -r "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
echo "SCREEN0: $(texts)"
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
shot "store_setup"

echo "=== لمسة على شعار المحل"
tap_text "شعار المحل"
sleep 4
shot "picker_open"
echo "SCREEN-PICKER: $(texts)"

echo "=== اختيار الصورة من المنتقي"
# الصورة الأولى في «Recent»: حوالي ١٧٪ عرض و٦٥٪ ارتفاع
tap_frac 17 65
sleep 3
tap_text "Add" || tap_text "Done" || tap_text "إضافة" || true
sleep 3
shot "after_pick"
echo "SCREEN-AFTER: $(texts)"
shot "store_setup_with_logo"

echo "=== الصور: $(ls screenshots/logo_*.png 2>/dev/null | wc -l)"
