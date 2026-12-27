#!/usr/bin/env bash
# صورة إيصال حقيقية من نسخة الريليز المنشورة نفسها: بنثبّت الـAPK، بنجهّز محل
# بالإيد من أول تشغيل، بنعمل فاتورة بيع، وبعدها صورة واحدة لشاشة الإيصال.
#   الاستخدام: receipt_from_release.sh [path/to/app-x86_64-release.apk]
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

# لمسة على خانة الكتابة رقم N (خانات الإدخال بتظهر EditText)
tap_edit() {
  dump
  python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
idx = int(sys.argv[1])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
edits = []
for n in t.iter('node'):
    cls = n.get('class') or ''
    if 'EditText' in cls and box(n):
        edits.append(box(n))
if idx >= len(edits):
    print('NO-EDIT', len(edits)); raise SystemExit(1)
b = edits[idx]
print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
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
    sleep 2
  done
  echo "FAIL «$label» — SCREEN: $(texts)"
  return 1
}

fill() {  # fill <index> <latin text>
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
  echo "FIELD$idx -> $(texts | head -c 200)"
}

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

APK="${1:-build/app/outputs/flutter-apk/app-x86_64-release.apk}"
echo "=== تثبيت النسخة: $APK"
ls -la "$APK" || { echo "APK MISSING: $APK"; exit 1; }
adb install -r "$APK" 2>&1 | tail -2
adb shell dumpsys package com.wared.app | tr -d '\r' | grep -m2 -E "versionName|versionCode"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
echo "SCREEN0: $(texts)"
shot launch

echo "=== تخطي التعريف"
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
echo "SCREEN1: $(texts)"

echo "=== بيانات المحل"
shot store_empty
fill 0 "Nour"
fill 1 "01000000000"
fill 2 "Minya"
shot store_filled
echo "STORE: $(texts)"
tap_text "ابدأ"
sleep 4
echo "SCREEN2: $(texts)"
shot home

echo "=== صنف جديد من شاشة الأصناف"
tap_text "الأصناف"
sleep 3
shot items_empty
echo "ITEMS: $(texts)"
tap_text "إضافة صنف"
sleep 3
shot new_item
echo "NEW-ITEM: $(texts)"
fill 0 "Rice"
fill 1 "25"
fill 2 "20"
fill 3 "50"
shot new_item_filled
echo "NEW-ITEM-FILLED: $(texts)"
tap_text "حفظ الصنف"
sleep 3
echo "AFTER-SAVE-ITEM: $(texts)"
shot items_with_item

echo "=== فاتورة بيع"
tap_text "الرئيسية"
sleep 2
tap_text "فاتورة جديدة"
sleep 3
shot invoice_empty
echo "INVOICE: $(texts)"
tap_text "إضافة صنف"
sleep 3
echo "PICKER: $(texts)"
tap_text "Rice"
sleep 2
shot invoice_with_item
echo "INVOICE-WITH-ITEM: $(texts)"
tap_text "مراجعة الفاتورة"
sleep 3
shot review
echo "REVIEW: $(texts)"
tap_text "حفظ الفاتورة"
sleep 4
echo "AFTER-SAVE: $(texts)"
tap_text "عرض الفاتورة"
sleep 4
echo "INVOICE-SCREEN: $(texts)"
shot invoice_detail
echo "=== شاشة الإيصال"
tap_text "الإيصال"
sleep 4
echo "RECEIPT-SCREEN: $(texts)"
shot receipt_final
echo "=== الصور: $(ls screenshots/receipt_*.png 2>/dev/null | wc -l)"
ls -la screenshots | tail -8
