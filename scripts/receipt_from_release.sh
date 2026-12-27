#!/usr/bin/env bash
# صورة واحدة لشاشة الإيصال من نسخة الريليز المنشورة نفسها (1.0.1 (23)).
# التطبيق مش مبني بـWALK، فمفيش بيانات مزروعة: بنمشي عليه بالإيد من أول تشغيل
# لحد شاشة الإيصال، وبعدين صورة واحدة.
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/receipt_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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
  for i in 1 2 3 4; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    echo "MISS «$label» ($i)"
    sleep 2
  done
  echo "FAIL «$label»"
  echo "SCREEN-NOW: $(texts)"
  return 1
}

# كتابة نص في الحقل اللي في التركيز: عربي لو لوحة ADBKeyboard اشتغلت، وإلا لاتيني
type_text() {
  local s="$1"
  adb shell am broadcast -a ADB_INPUT_TEXT --es msg "$s" >/dev/null 2>&1
  sleep 1
  local now
  now=$(texts)
  case "$now" in
    *"$s"*) echo "TYPE-OK «$s»"; return 0 ;;
  esac
  echo "TYPE-FALLBACK لاتيني"
  return 1
}

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
# تفعيل إمكانية الوصول بيخلّي فلاتر تفتح شجرة العناصر، فـuiautomator يشوف النصوص
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

echo "=== تثبيت لوحة مفاتيح تقبل العربي (اختياري)"
curl -sL -o /tmp/ADBKeyboard.apk https://github.com/senzhk/ADBKeyBoard/raw/master/ADBKeyboard.apk 2>/dev/null
if [ -s /tmp/ADBKeyboard.apk ]; then
  adb install -r /tmp/ADBKeyboard.apk >/dev/null 2>&1 && \
  adb shell ime enable com.android.adbkeyboard/.AdbIME >/dev/null 2>&1 && \
  adb shell ime set com.android.adbkeyboard/.AdbIME >/dev/null 2>&1 && echo "ADBKeyboard جاهزة"
fi

echo "=== تثبيت نسخة الريليز المنشورة"
APK=build/app/outputs/flutter-apk/app-x86_64-release.apk
ls -la "$APK" || { echo "APK MISSING: $APK"; ls -R build | head -20; }
adb install -r "$APK" 2>&1 | tail -2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
echo "SCREEN0: $(texts)"

echo "=== تخطي التعريف"
tap_text "تخطي" || tap_text "ابدأ الآن"

echo "=== بيانات المحل"
tap_text "اسم المحل"
type_text "بقالة النور" || adb shell input text "Nour"
tap_text "رقم الهاتف"
type_text "01000000000" || adb shell input text "01000000000"
tap_text "العنوان"
type_text "شارع الجمهورية، المنيا" || adb shell input text "Minya"
shot "store"
tap_text "ابدأ"
sleep 3
echo "SCREEN1: $(texts)"

echo "=== فاتورة بيع"
tap_text "فاتورة جديدة"
sleep 2
tap_text "إضافة صنف"
sleep 2
tap_text "اسم الصنف"
type_text "أرز مصري" || adb shell input text "Rice"
tap_text "سعر البيع"
type_text "25" || adb shell input text "25"
shot "item_sheet"
tap_text "حفظ الصنف"
sleep 2
tap_text "أرز مصري" || tap_text "Rice"
sleep 2
shot "invoice_with_item"
tap_text "مراجعة الفاتورة"
sleep 2
tap_text "حفظ الفاتورة"
sleep 3
tap_text "عرض الفاتورة"
sleep 3
echo "SCREEN2: $(texts)"
shot "receipt_final"
echo "=== الصور: $(ls screenshots/receipt_*.png 2>/dev/null | wc -l)"
ls -la screenshots | tail -6
