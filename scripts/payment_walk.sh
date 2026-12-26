#!/usr/bin/env bash
# مسار الدفعة والإرجاع بإيد adb على التطبيق الحقيقي (مش تحت flutter test).
#
# التطبيق لازم يكون مبني بـ--dart-define=WALK=true:
#   - بيفعّل الـsemantics عشان uiautomator يشوف نصوص العناصر وحدودها
#   - بيزرع بيانات حقيقية في قاعدة البيانات الحقيقية (عميل + صنفين + فاتورة آجلة)
# كل خطوة بعد كده بتتعمل بـadb tap على الشاشة الحقيقية وبتتصوّر بـscreencap.
set +e
# إخفاء نوافذ ANR/الانهيار: نافذة «Pixel Launcher isn't responding» كانت بتمنع
# كل اللمسات في الرن السابق (كل خطوة كانت بترجع FAIL وSCREEN-NOW = نفس النافذة).
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots
N=0

shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/walk_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }
# سحب شجرة العناصر: بنمسح الملف الأول عشان ما نقراش نسخة قديمة لو الـdump فشل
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

bounds_of() {
  python3 - "$1" <<'PY2'
import sys, re, xml.etree.ElementTree as ET
want = sys.argv[1].strip()
BIDI = dict.fromkeys(map(ord, '\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'), None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
for n in t.iter('node'):
    if norm(n.get('text')) == want or norm(n.get('content-desc')) == want:
        print(n.get('bounds')); raise SystemExit(0)
raise SystemExit(1)
PY2
}

tap_text() {
  local label="$1" c
  for i in 1 2 3 4; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    echo "MISS «$label» (محاولة $i)"
    [ "$i" = "4" ] && echo "SCREEN-NOW: $(texts)"
    sleep 2
  done
  echo "FAIL «$label»"
  return 1
}

tap_region() {
  local c
  dump
  c=$(python3 - "$@" <<'PY'
import sys, re, xml.etree.ElementTree as ET
x1, y1, x2, y2 = map(int, sys.argv[1:5])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
best = None
for n in t.iter('node'):
    if n.get('clickable') != 'true': continue
    m = re.findall(r'\d+', n.get('bounds') or '')
    if len(m) != 4: continue
    a, b, c, d = map(int, m)
    if a >= x1 and b >= y1 and c <= x2 and d <= y2:
        if best is None or b < best[1]: best = ((a + c) // 2, (b + d) // 2)
if best: print(f'{best[0]} {best[1]}'); raise SystemExit(0)
raise SystemExit(1)
PY
)
  if [ -n "$c" ]; then echo "TAP region($*) $c"; adb shell input tap $c; sleep 2; return 0; fi
  echo "MISS region($*)"
  return 1
}

# قياسات دقيقة من شجرة العناصر: حدود الفاب وحدود الشريط السفلي والشريط العلوي
measure() {
  dump
  python3 - <<'PY2'
import re, xml.etree.ElementTree as ET
BIDI = dict.fromkeys(map(ord, '\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'), None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t = ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
root = t.getroot()
hier = root if root.tag == 'hierarchy' else root.find('hierarchy')
if hier is None: print('NO-HIERARCHY'); raise SystemExit
first = hier[0] if len(hier) else None
print('APP-WINDOW-BOUNDS', first.get('bounds') if first is not None else '?')
parent = {}
for p in hier.iter():
    for c in p:
        parent[c] = p
def find(label):
    for n in hier.iter('node'):
        if norm(n.get('text')) == label or norm(n.get('content-desc')) == label: return n
    return None
def num(b):
    m = re.findall(r'-?\d+', b or '')
    return list(map(int, m)) if len(m) == 4 else None
for label in ['add', 'الرئيسية', 'الفواتير', 'الأصناف', 'التقارير', 'صباح الخير', 'مساء الخير']:
    n = find(label)
    if n is None:
        print('NODE', label, 'NOT-FOUND'); continue
    chain = []
    q = n
    for _ in range(4):
        q = parent.get(q)
        if q is None: break
        chain.append(q.get('bounds'))
    b = num(n.get('bounds'))
    centre = f'{(b[0]+b[2])/2} {(b[1]+b[3])/2}' if b else '?'
    print('NODE', label, 'bounds', n.get('bounds'), 'centre', centre, 'ancestors', chain)
PY2
}

back() { adb shell input keyevent 4; sleep 2; }
wait_app() {
  for i in $(seq 1 25); do
    if adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus.*com.wared.app"; then
      echo "APP IN FOREGROUND"; return 0
    fi
    sleep 1
  done
  echo "APP NOT IN FOREGROUND:"; adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" | head -4
  return 1
}
ensure_app() {
  if ! adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus.*com.wared.app"; then
    echo "APP-LOST — إعادة تشغيل"
    adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1
    sleep 5
    wait_app
  fi
}
check() { if echo "$1" | grep -q "$2"; then echo "CHECK-OK $2"; else echo "CHECK-MISS $2"; fi; }

echo "=== [walk] شريط التنقل الثلاثي (نظام أندرويد)"
adb shell cmd overlay list 2>/dev/null | grep -i navbar
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton 2>&1
sleep 12

echo "=== [walk] تثبيت نسخة المسار"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 6
shot 01_home_3button
dump
echo "HOME-TEXTS: $(texts)"
echo "NAV-ICON-BOUNDS: $(bounds_of home)"
adb shell dumpsys window displays 2>/dev/null | grep -E "stable=|mCurrentFocus" | head -3

ensure_app
echo "=== [walk] الفواتير → فاتورة جديدة → الفاتورة"
tap_text "receipt_long"
shot 02_invoices
echo "INVOICES-TEXTS: $(texts)"
tap_text "فاتورة جديدة"
shot 03_new_invoice
echo "NEW-INVOICE-TEXTS: $(texts)"
back
tap_text "محمود عبد الله" || tap_region 0 500 1080 2200
shot 04_invoice_detail
T=$(texts); echo "DETAIL-TEXTS: $T"; check "$T" "إرجاع"
echo "DETAIL-BOTTOM-BOUNDS: $(bounds_of إرجاع) / $(bounds_of الإيصال)"

ensure_app
echo "=== [walk] الإعدادات → العملاء → العميل"
tap_text "home"
tap_text "settings"
shot 05_settings
echo "SETTINGS-TEXTS: $(texts)"
tap_text "العملاء"
shot 06_customers
echo "CUSTOMERS-TEXTS: $(texts)"
tap_text "محمود عبد الله"
shot 07_customer_before_pay
T=$(texts); echo "CUST-DETAIL-TEXTS: $T"; check "$T" "تسجيل دفعة"
echo "PAY-BTN-BOUNDS: $(bounds_of تسجيل دفعة)"

ensure_app
echo "=== [walk] تسجيل الدفعة"
tap_text "تسجيل دفعة"
shot 08_payment_dialog
echo "DIALOG-TEXTS: $(texts)"
tap_text "حفظ"
sleep 3
shot 09_customer_after_pay
T=$(texts); echo "AFTER-PAY-TEXTS: $T"; check "$T" "0.00"

ensure_app
echo "=== [walk] حالة الفاتورة بعد الدفعة"
back; back; back
tap_text "receipt_long"
tap_text "محمود عبد الله" || tap_region 0 500 1080 2200
shot 10_invoice_paid
T=$(texts); echo "INVOICE-AFTER-PAY: $T"; check "$T" "مدفوعة"

ensure_app
echo "=== [walk] الإرجاع"
tap_text "إرجاع"
shot 11_return_dialog
echo "RETURN-DIALOG: $(texts)"
tap_text "تأكيد الإرجاع"
sleep 3
shot 12_invoice_returned
T=$(texts); echo "INVOICE-AFTER-RETURN: $T"; check "$T" "مرتجعة"

ensure_app
echo "=== [walk] الرجوع للتابات من شاشة الفاتورة"
back
ensure_app

echo "=== [walk] الإعدادات → العملاء → المصاريف → المزامنة"
tap_text "home"
tap_text "settings"
shot 13_settings
echo "SETTINGS-TEXTS: $(texts)"
tap_text "العملاء"
shot 14_customers
echo "CUSTOMERS-TEXTS: $(texts)"
back
tap_text "المصاريف"
shot 15_expenses
echo "EXPENSES-TEXTS: $(texts)"
back
tap_text "المزامنة السحابية"
shot 16_sync
T=$(texts); echo "SYNC-TEXTS: $T"; check "$T" "تسجيل الدخول"
back
back

echo "=== [walk] التقارير + الأصناف"
ensure_app
tap_text "monitoring"
shot 17_reports
echo "REPORTS-TEXTS: $(texts)"
tap_text "inventory_2"
shot 18_items
echo "ITEMS-TEXTS: $(texts)"

echo "=== [walk] قياسات المنطقة الآمنة — threebutton"
adb shell wm size; adb shell wm density
adb shell dumpsys window 2>/dev/null | grep -iE "mStableInsets|mContentInsets|mCurrentFocus" | head -6
measure
shot 19_home_threebutton_measure

echo "=== [walk] قياسات المنطقة الآمنة — gesture"
adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural 2>&1
sleep 12
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 5
adb shell dumpsys window 2>/dev/null | grep -iE "mStableInsets|mContentInsets" | head -4
measure
shot 20_home_gestural_measure

echo "صور المسار: $(ls screenshots/walk_*.png 2>/dev/null | wc -l)"
