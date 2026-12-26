#!/usr/bin/env bash
# مسار الدفعة والإرجاع بإيد adb على التطبيق الحقيقي (مش تحت flutter test).
#
# التطبيق لازم يكون مبني بـ--dart-define=WALK=true:
#   - بيفعّل الـsemantics عشان uiautomator يشوف نصوص العناصر وحدودها
#   - بيزرع بيانات حقيقية في قاعدة البيانات الحقيقية (عميل + صنفين + فاتورة آجلة)
# كل خطوة بعد كده بتتعمل بـadb tap على الشاشة الحقيقية وبتتصوّر بـscreencap.
set +e
mkdir -p screenshots
N=0

shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/walk_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null; }

texts() {
  dump
  python3 - <<'PY'
import xml.etree.ElementTree as ET
try: t = ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
v = []
for n in t.iter('node'):
    s = (n.get('text') or '').strip() or (n.get('content-desc') or '').strip()
    if s: v.append(s)
print(' | '.join(v))
PY
}

center_of() {
  python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
want = sys.argv[1]
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
nodes = list(t.iter('node'))
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
def out(n):
    b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
for n in nodes:
    for k in ('text', 'content-desc'):
        if (n.get(k) or '').strip() == want and box(n): out(n); raise SystemExit(0)
for n in nodes:
    for k in ('text', 'content-desc'):
        if want in (n.get(k) or '') and box(n): out(n); raise SystemExit(0)
raise SystemExit(1)
PY
}

tap_text() {
  local label="$1" c
  for i in 1 2 3 4; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    echo "MISS «$label» (محاولة $i)"
    [ "$i" = "4" ] && { echo "SCREEN-NOW: $(texts)"; }
    sleep 2
  done
  echo "FAIL «$label»"
  return 1
}

# يضغط أول عنصر قابل للضغط جوه مستطيل الشاشة: tap_region x1 y1 x2 y2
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

echo "=== [walk] تثبيت نسخة المسار"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 6
shot 01_home
echo "HOME-TEXTS: $(texts)"

echo "=== [walk] الفواتير → الفاتورة"
tap_text "الفواتير"
shot 02_invoices
echo "INVOICES-TEXTS: $(texts)"
tap_region 0 500 1080 2100
shot 03_invoice_detail
echo "DETAIL-TEXTS: $(texts)"

echo "=== [walk] العملاء → دفعة"
back
tap_text "الرئيسية"
tap_region 0 100 320 460
shot 04_settings
echo "SETTINGS-TEXTS: $(texts)"
tap_text "العملاء"
shot 05_customers
echo "CUSTOMERS-TEXTS: $(texts)"
tap_text "محمود عبد الله"
shot 06_customer_before_pay
echo "CUST-DETAIL-TEXTS: $(texts)"
tap_text "تسجيل دفعة"
shot 07_payment_dialog
echo "DIALOG-TEXTS: $(texts)"
tap_text "حفظ"
sleep 3
shot 08_customer_after_pay
echo "AFTER-PAY-TEXTS: $(texts)"

echo "=== [walk] التأكد من حالة الفاتورة"
back
tap_text "الرئيسية"
tap_text "الفواتير"
tap_region 0 500 1080 2100
shot 09_invoice_paid
echo "INVOICE-AFTER-PAY: $(texts)"

echo "=== [walk] الإرجاع"
tap_text "إرجاع"
shot 10_return_dialog
echo "RETURN-DIALOG: $(texts)"
tap_text "تأكيد الإرجاع"
sleep 3
shot 11_invoice_returned
echo "INVOICE-AFTER-RETURN: $(texts)"

echo "=== [walk] شاشة المزامنة"
back
tap_text "الرئيسية"
tap_region 0 100 320 460
shot 12_settings
tap_text "المزامنة السحابية"
shot 13_sync
echo "SYNC-TEXTS: $(texts)"

echo "=== [walk] صور إضافية"
back
tap_text "الرئيسية"
tap_text "التقارير"
shot 14_reports
echo "REPORTS-TEXTS: $(texts)"
tap_text "الرئيسية"
tap_text "الأصناف"
shot 15_items
echo "ITEMS-TEXTS: $(texts)"
echo "صور المسار: $(ls screenshots/walk_*.png 2>/dev/null | wc -l)"
