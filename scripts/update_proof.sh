#!/usr/bin/env bash
# إثبات مسار التحديث الصغير من غير تدخّل:
#   ١) نثبّت النسخة القديمة المنشورة (1.0.1 (23)) على المحاكي.
#   ٢) نفتح التطبيق وندخل الإعدادات ← تحديث التطبيق.
#   ٣) التطبيق بيقرأ ملف الإصدارات، بينزّل الفرق بس، بيبني النسخة الجديدة من
#      ملفه المثبت، بيتأكد من البصمة والتوقيع، وبيسلّمها لأندرويد.
#   ٤) نأكيد التثبيت، وبعدها نتأكد إن الإصدار بقى الجديد، وإن شعار المحل شغال.
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/update_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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

wait_text() {
  local want="$1" tries="${2:-20}" t
  for _i in $(seq 1 "$tries"); do
    t=$(texts)
    case "$t" in *"$want"*) echo "SEEN «$want»"; return 0 ;; esac
    sleep 3
  done
  echo "TIMEOUT «$want» — SCREEN: $(texts)"
  return 1
}

tap_edit() {
  dump
  python3 - "$1" <<'PY2'
import sys, re, xml.etree.ElementTree as ET
idx = int(sys.argv[1])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
edits = [box(n) for n in t.iter('node') if 'EditText' in (n.get('class') or '') and box(n)]
if idx >= len(edits):
    print('NO-EDIT'); raise SystemExit(1)
b = edits[idx]
print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}

fill() {
  local idx="$1" s="$2" c
  c=$(tap_edit "$idx")
  if [ -z "$c" ] || [ "${c#NO-EDIT}" != "$c" ]; then echo "NO-FIELD $idx"; return 1; fi
  echo "TAP field$idx $c"
  adb shell input tap $c
  sleep 1
  adb shell input text "$s"
  sleep 1
  adb shell input keyevent 4 >/dev/null 2>&1
  sleep 1
}

tap_frac() {
  local fx="$1" fy="$2" size w h
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  local x=$(( ${w%.*} * fx / 100 )) y=$(( ${h%.*} * fy / 100 ))
  echo "TAP frac($fx,$fy) -> $x $y"
  adb shell input tap "$x" "$y"
  sleep 2
}

version_now() {
  adb shell dumpsys package com.wared.app 2>/dev/null | tr -d '\r' | grep -m1 versionName | awk -F= '{print $2}' | awk '{print $1}'
}
code_now() {
  adb shell dumpsys package com.wared.app 2>/dev/null | tr -d '\r' | grep -m1 versionCode | awk -F= '{print $2}' | awk '{print $1}'
}

APK_OLD="$1"
TARGET_VERSION="${2:-1.0.3}"
echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

echo "=== تثبيت النسخة القديمة"
ls -la "$APK_OLD" || { echo "OLD APK MISSING: $APK_OLD"; exit 1; }
adb install -r -d "$APK_OLD" 2>&1 | tail -2
echo "BEFORE: $(version_now) ($(code_now))"

# السماح للتطبيق إنه يطلب تثبيت تحديث لنفسه
adb shell appops set com.wared.app REQUEST_INSTALL_PACKAGES allow >/dev/null 2>&1
adb shell appops set com.wared.app INSTALL_PACKAGES allow >/dev/null 2>&1

# صورة في المعرض عشان نتحقق من شعار المحل بعد التحديث
adb push assets/test/logo_source.png /sdcard/Pictures/logo_source.png >/dev/null 2>&1
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/logo_source.png >/dev/null 2>&1

echo "=== فتح التطبيق"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
echo "SCREEN0: $(texts)"
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
echo "AFTER-SKIP: $(texts)"
# أول تشغيل: بيانات المحل لازمة قبل ما الرئيسية تفتح
fill 0 "Nour"
fill 1 "01000000000"
fill 2 "Minya"
shot store_filled
tap_text "ابدأ"
sleep 4
shot home
echo "AFTER-STORE: $(texts)"

echo "=== الإعدادات ← تحديث التطبيق"
tap_frac 10 9
sleep 4
shot settings
echo "SETTINGS-SCREEN: $(texts)"
# صف «تحديث التطبيق» تحت، فلازم ننزل في القائمة
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 2; }
swipe_up
swipe_up
shot settings_scrolled
echo "SETTINGS-SCROLLED: $(texts)"
tap_text "تحديث التطبيق"
sleep 3
shot update_checking
wait_text "يتوفر إصدار جديد" 20
shot update_available
echo "UPDATE-SCREEN: $(texts)"

echo "=== تنزيل الفرق وتثبيته"
# زر «تنزيل وتثبيت» في نص الكارت
tap_frac 50 29
sleep 10
shot downloading
# مربع التثبيت من أندرويد: بنستنى التركيز يبقى على مثبّت الحزم
INSTALLER=0
for _i in $(seq 1 40); do
  focus=$(adb shell dumpsys window 2>/dev/null | tr -d '\r' | grep -m1 mCurrentFocus)
  case "$focus" in
    *packageinstaller*|*permissioncontroller*) echo "INSTALLER-UP: $focus"; INSTALLER=1; break ;;
  esac
  sleep 3
done
shot installer_dialog
echo "FOCUS-NOW: $(adb shell dumpsys window 2>/dev/null | tr -d '\r' | grep -m1 mCurrentFocus)"
if [ "$INSTALLER" = "1" ]; then
  tap_text "تحديث" || tap_text "Update" || tap_text "تثبيت" || tap_text "Install" || adb shell input keyevent 66
  sleep 8
  shot after_tap_install
  tap_text "فتح" || tap_text "Open" || true
else
  echo "INSTALLER-DID-NOT-APPEAR"
  shot installer_missing
fi
sleep 8
shot after_install

echo "=== الإصدار بعد التحديث"
AFTER_VER=$(version_now)
AFTER_CODE=$(code_now)
echo "AFTER: $AFTER_VER ($AFTER_CODE)"

if [ "$AFTER_VER" = "$TARGET_VERSION" ]; then
  echo "UPDATE-OK $AFTER_VER ($AFTER_CODE)"
else
  echo "UPDATE-FAILED — الإصدار لسه $AFTER_VER ($AFTER_CODE)"
fi

echo "=== شعار المحل بعد التحديث"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 10
tap_frac 10 9
sleep 3
tap_text "بيانات المحل" || tap_text "Nour" || tap_text "بقالة النور"
sleep 2
shot store_setup
tap_text "شعار المحل"
sleep 4
shot logo_picker
echo "PICKER-SCREEN: $(texts)"
tap_frac 17 65
sleep 3
tap_text "Add" || tap_text "Done" || tap_text "إضافة" || true
sleep 3
shot logo_after_pick

echo "=== الصور: $(ls screenshots/update_*.png 2>/dev/null | wc -l)"
ls -la screenshots | tail -8
if [ "$AFTER_VER" = "$TARGET_VERSION" ]; then exit 0; else exit 1; fi
