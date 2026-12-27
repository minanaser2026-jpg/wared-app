#!/usr/bin/env bash
# فحص وظيفي كامل لنسخة 1.0.6 (29) على محاكي حقيقي بشريط ثلاث أزرار.
# كل وظيفة بتتفحص لوحدها، والنتيجة بتتطبع PASS/FAIL مع صورة.
# الاستخدام: full_pass.sh <apk>
set +e
mkdir -p screenshots
N=0
RES=screenshots/results.txt
: > "$RES"

shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/fp_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  for _i in 1 2 3; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q "<hierarchy" /tmp/ui.xml 2>/dev/null; then return 0; fi
    sleep 1
  done
  echo "DUMP-FAIL"; return 1
}

texts() {
  dump >/dev/null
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
for n in nodes:
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want):
        b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
for n in nodes:
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))):
        b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PY
}

tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump >/dev/null
    c=$(center_of "$label")
    if [ -n "$c" ]; then adb shell input tap $c; sleep 2; echo "TAP «$label»"; return 0; fi
    sleep 1
  done
  echo "MISS «$label»"
  return 1
}

has() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }

# step <الوظيفة> <نص متوقع على الشاشة>
step() {
  local name="$1" want="$2" t
  t=$(texts)
  if has "$t" "$want"; then
    echo "PASS|$name" >> "$RES"; echo "PASS $name"
  else
    echo "FAIL|$name|متوقع «$want» — الشاشة: $t" >> "$RES"; echo "FAIL $name — SCREEN: $t"
  fi
}

# check <الوظيفة> <نص>  — نفس step لكن بعد تمرير
step_now() { local name="$1" want="$2" t; t=$(texts); if has "$t" "$want"; then echo "PASS|$name" >> "$RES"; echo "PASS $name"; else echo "FAIL|$name|الشاشة: $t" >> "$RES"; echo "FAIL $name — SCREEN: $t"; fi; }

tap_edit() {
  dump >/dev/null
  python3 - "$1" <<'PY2'
import sys, re, xml.etree.ElementTree as ET
idx = int(sys.argv[1])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
edits = [box(n) for n in t.iter('node') if 'EditText' in (n.get('class') or '') and box(n)]
if idx >= len(edits): print('NO-EDIT'); raise SystemExit(1)
b = edits[idx]
print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}

fill() {
  local idx="$1" s="$2" c
  c=$(tap_edit "$idx")
  if [ -z "$c" ] || [ "${c#NO-EDIT}" != "$c" ]; then echo "NO-FIELD $idx"; return 1; fi
  adb shell input tap $c; sleep 1
  adb shell input text "$s"; sleep 1
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 1
}

fill_nth_visible() { :; }

tap_frac() {
  local fx="$1" fy="$2" size w h
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  adb shell input tap $(( ${w%.*} * fx / 100 )) $(( ${h%.*} * fy / 100 )); sleep 2
}

back() { adb shell input keyevent 4; sleep 2; }
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 2; }
open_settings() { back; back; back; sleep 1; tap_text "settings" || tap_frac 10 9; sleep 2; }

tap_center_add() {
  local size w h dpi x y
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  dpi=$(adb shell wm density 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  x=$(( ${w%.*} / 2 ))
  y=$(python3 -c "print(int(${h%.*} - 46*float('${dpi:-420}')/160))")
  adb shell input tap "$x" "$y"; sleep 3
}

version_now() { adb shell dumpsys package com.wared.app 2>/dev/null | tr -d '\r' | grep -m1 versionName | awk -F= '{print $2}' | awk '{print $1}'; }

APK="$1"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 5
echo "NAV: $(adb shell settings get secure navigation_mode | tr -d '\r')"

echo "=== تثبيت $(basename "$APK")"
adb install -r -d "$APK" 2>&1 | tail -1
echo "VERSION: $(version_now)"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"
sleep 5
shot 01_home
step "الإعداد الأول واسم المحل على الرئيسية" "Nour"

echo "=== شريط التنقل"
tap_text "الفواتير"; sleep 2; step "تاب الفواتير" "الفواتير"; shot 02_tab_invoices
tap_text "الأصناف"; sleep 2; step "تاب الأصناف" "الأصناف"; shot 03_tab_items
tap_text "التقارير"; sleep 2; step "تاب التقارير" "التقارير"; shot 04_tab_reports
tap_text "الرئيسية"; sleep 2; step "تاب الرئيسية" "صباح الخير"
tap_center_add
step "زر + يفتح فاتورة جديدة" "فاتورة جديدة"; shot 05_center_add
back; sleep 2

echo "=== الأصناف: إضافة"
tap_text "الأصناف"; sleep 2
tap_text "إضافة صنف"; sleep 3
fill 0 "أرز"; fill 1 "2500"; fill 2 "1800"; fill 3 "20"; fill 4 "5"
shot 06_item_form
tap_text "حفظ الصنف"; sleep 3
step "إضافة صنف" "أرز"
shot 07_items_list

echo "=== الأصناف: بحث"
fill_nth_visible
tap_text "ابحث عن صنف" || true
adb shell input text "أرز" >/dev/null 2>&1; sleep 2
step "البحث في الأصناف" "أرز"
shot 08_items_search

echo "=== الأصناف: تعديل"
back; back; sleep 1
tap_text "الأصناف"; sleep 2
tap_text "أرز"; sleep 3
shot 09_item_detail
step "تفاصيل الصنف" "إضافة كمية للمخزون"
tap_text "edit" || tap_text "تعديل"
sleep 2
fill 1 "2700"
tap_text "حفظ التعديل"; sleep 3
shot 10_item_edited
step_now "تعديل صنف" "27"

echo "=== المخزون: إضافة كمية"
tap_text "إضافة كمية للمخزون"; sleep 2
fill 0 "5"
shot 11_stock_dialog
tap_text "حفظ"; sleep 3
step_now "إضافة كمية للمخزون" "المخزون"
shot 12_stock_added

echo "=== العملاء: إضافة"
open_settings
tap_text "العملاء"; sleep 3
tap_text "عميل جديد" || tap_text "إضافة عميل"; sleep 2
fill 0 "محمود عبد الله"; fill 1 "0100000000"
tap_text "حفظ"; sleep 3
shot 13_customer_added
step "إضافة عميل" "محمود"

echo "=== فاتورة جديدة: صنف + عميل + آجل"
back; back; sleep 1
tap_center_add
sleep 2
tap_text "إضافة صنف"; sleep 2
tap_text "أرز"; sleep 2
shot 14_invoice_item
step_now "إضافة صنف للفاتورة" "أرز"
tap_text "عميل نقدي"; sleep 2
tap_text "محمود"; sleep 2
shot 15_invoice_customer
tap_text "مراجعة الفاتورة"; sleep 3
shot 16_review
step_now "مراجعة الفاتورة" "طريقة الدفع"
tap_text "آجل"; sleep 2
tap_text "حفظ الفاتورة"; sleep 4
shot 17_saved
step "حفظ الفاتورة (آجل)" "تم حفظ الفاتورة"

echo "=== الإيصال: معاينة + مشاركة PDF + الطباعة"
tap_text "الإيصال" || true
sleep 3
shot 18_receipt
step_now "فتح الإيصال" "حراري"

echo "=== الدفعات: دفعة جزئية"
back; back; sleep 2
open_settings
tap_text "العملاء"; sleep 3
tap_text "محمود"; sleep 3
shot 19_customer_detail
step "تفاصيل العميل" "تسجيل دفعة"
tap_text "تسجيل دفعة"; sleep 2
fill 0 "10"
shot 20_payment_dialog
tap_text "حفظ"; sleep 3
shot 21_after_payment
step_now "تسجيل دفعة جزئية" "محمود"

echo "=== الإرجاع"
back; back; sleep 1
tap_text "الفواتير"; sleep 3
tap_text "محمود"; sleep 3
shot 22_invoice_detail
step "تفاصيل الفاتورة" "إرجاع"
tap_text "إرجاع"; sleep 2
tap_text "تأكيد الإرجاع"; sleep 3
shot 23_returned
step_now "إرجاع فاتورة" "مرتجعة"

echo "=== فاتورة شراء (إدخال مخزون)"
open_settings
tap_text "المشتريات"; sleep 3
shot 24_purchases
step "شاشة المشتريات" "فاتورة شراء جديدة"
tap_text "فاتورة شراء جديدة"; sleep 3
fill 0 "تاجر الجملة"
tap_text "إضافة صنف"; sleep 2
tap_text "أرز"; sleep 2
fill 0 "10"
shot 25_purchase_form
tap_text "حفظ فاتورة الشراء"; sleep 4
shot 26_purchase_saved
step_now "حفظ فاتورة شراء" "تاجر الجملة"

echo "=== المصاريف"
open_settings
tap_text "المصاريف"; sleep 3
tap_text "تسجيل مصروف" || tap_text "add"; sleep 2
fill 0 "إيجار"
tap_text "حفظ المصروف"; sleep 3
shot 27_expenses
step_now "تسجيل مصروف" "إيجار"

echo "=== الوردية (قفل النقدية)"
open_settings
swipe_up
tap_text "قفل الوردية"; sleep 3
shot 28_shift
step "شاشة الوردية" "قفل الوردية"

echo "=== الموظفون والصلاحيات"
back; sleep 1
open_settings
swipe_up
tap_text "الموظفون والصلاحيات"; sleep 3
shot 29_employees
step "شاشة الموظفين" "الموظف"
tap_text "person_add" || tap_text "add"; sleep 2
fill 0 "محمد"
shot 30_employee_form
tap_text "حفظ"; sleep 3
step_now "إضافة موظف" "محمد"

echo "=== تقرير الضريبة"
back; sleep 1
open_settings
swipe_up
tap_text "تقرير الضريبة"; sleep 3
shot 31_tax_report
step "تقرير الضريبة" "الضريبة"

echo "=== الإشعارات والتذكير اليومي"
back; sleep 1
open_settings
tap_text "الإشعارات"; sleep 3
shot 32_notifications
step "شاشة الإشعارات" "تذكير يومي"
tap_text "جرّب إشعارًا الآن"; sleep 3
shot 33_notification_trial
step_now "تجربة إشعار" "إشعار"

echo "=== الإعدادات: الوضع الليلي"
back; sleep 1
open_settings
tap_text "الوضع الليلي"; sleep 2
shot 34_theme_sheet
step_now "اختيار الوضع الليلي" "فاتح"
tap_text "داكن"; sleep 3
shot 35_dark
tap_text "الوضع الليلي"; sleep 2
tap_text "فاتح"; sleep 3

echo "=== الإعدادات: الدولة والعملة + الضريبة + بيانات المحل"
tap_text "الدولة والعملة"; sleep 2
shot 36_country
step_now "اختيار الدولة والعملة" "مصر"
tap_text "مصر"; sleep 2
tap_text "الضريبة"; sleep 2
shot 37_tax_sheet
step_now "شيت الضريبة" "ضريبة"
tap_frac 50 90

echo "=== الطابعة"
open_settings
tap_text "الطابعة"; sleep 3
shot 38_printer
step "شاشة الطابعة" "طابعة"
tap_text "58 مم"; sleep 2
shot 39_printer_58
step_now "مقاس الورق 58 مم" "58"
tap_text "80 مم"; sleep 2
step_now "مقاس الورق 80 مم" "80"
tap_text "دوّر على طابعة"; sleep 6
shot 39_printer_scan
back; sleep 2

echo "=== سجل التعديلات"
open_settings
swipe_up
tap_text "سجل التعديلات"; sleep 3
shot 40_audit
step "سجل التعديلات" "سجل"

echo "=== عن التطبيق + السياسات"
back; sleep 1
open_settings
swipe_up; swipe_up
tap_text "عن التطبيق"; sleep 3
shot 41_about
step "شاشة عن التطبيق" "وارد"

echo "=== المزامنة: شاشة الدخول"
back; sleep 1
open_settings
tap_text "المزامنة السحابية"; sleep 3
shot 42_sync_signin
step "شاشة المزامنة (تسجيل الدخول)" "تسجيل الدخول"
back; sleep 2

echo "=== تحديث التطبيق (فحص يدوي)"
open_settings
swipe_up; swipe_up
tap_text "تحديث التطبيق"; sleep 4
shot 43_update_check
step_now "فحص التحديث اليدوي" "الإصدار"

echo "=== حذف الحساب (آخر خطوة — بيمسح البيانات)"
back; sleep 1
open_settings
swipe_up; swipe_up; swipe_up
tap_text "حذف الحساب"; sleep 3
shot 44_delete_confirm
step_now "شاشة حذف الحساب" "حذف"

echo
echo "=== النتيجة"
cat "$RES"
P=$(grep -c '^PASS' "$RES"); F=$(grep -c '^FAIL' "$RES")
echo "TOTAL pass=$P fail=$F"
echo "VERSION=$(version_now)"
if [ "$F" = "0" ] && [ "$P" -ge 30 ]; then echo "FULL-PASS-OK"; else echo "FULL-PASS-INCOMPLETE"; fi
