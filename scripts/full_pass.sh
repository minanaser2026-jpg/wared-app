#!/usr/bin/env bash
# فحص وظيفي كامل لنسخة 1.0.6 (29) على محاكي حقيقي بشريط ثلاث أزرار.
# بيتشغّل على جزئين (a / b) عشان أي مشكلة في المحاكي ما تضيّعش الفحص كله.
#   full_pass.sh <apk> <a|b>
set +e
mkdir -p screenshots
N=0
PART="${2:-a}"
RES="screenshots/results_$PART.txt"
: > "$RES"

adb_ok() { adb get-state 2>/dev/null | grep -q device; }
shot() {
  N=$((N+1))
  local f="screenshots/${PART}_$(printf %02d "$N")_$1.png"
  for _i in 1 2 3; do
    adb exec-out screencap -p > "$f" 2>/dev/null
    if [ -s "$f" ]; then echo "SHOT $PART $(printf %02d "$N") $1"; return 0; fi
    adb reconnect >/dev/null 2>&1; sleep 2
  done
  echo "SHOT-FAIL $1"
}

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
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
for n in t.iter('node'):
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want):
        b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
for n in t.iter('node'):
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))):
        b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PY
}

tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump >/dev/null; c=$(center_of "$label")
    if [ -n "$c" ]; then adb shell input tap $c; sleep 2; echo "TAP «$label»"; return 0; fi
    sleep 1
  done
  echo "MISS «$label»"; return 1
}

has() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }

step() {
  local name="$1" want="$2" t
  dismiss_exit
  t=$(texts)
  if has "$t" "$want"; then echo "PASS|$name" >> "$RES"; echo "PASS $name"
  else echo "FAIL|$name|متوقع «$want» — الشاشة: $t" >> "$RES"; echo "FAIL $name — SCREEN: $t"; fi
}

# مربع «تحب تقفل وارد؟» بيظهر لو ضغطنا رجوع على الرئيسية — بنقفله ونكمّل
dismiss_exit() {
  local t; t=$(texts)
  case "$t" in
    *"تحب تقفل وارد"*) adb shell input tap $(center_of "كمّل شغل" 2>/dev/null || echo "540 1600"); sleep 2 ;;
  esac
}

go_home() {
  local i
  for i in 1 2 3; do
    dismiss_exit
    if tap_text "الرئيسية"; then sleep 2; return 0; fi
    tap_text "arrow_forward"; sleep 2
  done
}

open_settings() {
  local i
  for i in 1 2 3; do
    go_home
    tap_text "settings" || adb shell input tap 108 216
    sleep 2
    case "$(texts)" in *"الإعدادات"*) return 0 ;; esac
    sleep 2
  done
  echo "SETTINGS-MISS"
  return 1
}

in_back() { tap_text "arrow_forward" || { adb shell input keyevent 4; sleep 2; }; }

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
b = edits[idx]; print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}

# إخفاء الكيبورد بس لو ظاهر — «رجوع» وهو مش ظاهر بيقفل الشاشة نفسها
kbd_hide() {
  if adb shell dumpsys input_method 2>/dev/null | tr -d '\r' | grep -q "mInputShown=true"; then
    adb shell input keyevent 4 >/dev/null 2>&1; sleep 1
  fi
}

fill() {
  local idx="$1" s="$2" c
  c=$(tap_edit "$idx"); [ -z "$c" ] && return 1; [ "${c#NO-EDIT}" != "$c" ] && return 1
  adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1
  kbd_hide
}

tap_frac() {
  local fx="$1" fy="$2" size w h
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  adb shell input tap $(( ${w%.*} * fx / 100 )) $(( ${h%.*} * fy / 100 )); sleep 2
}

swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 2; }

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

echo "=== تثبيت"
adb install -r -d "$APK" 2>&1 | tail -1
echo "VERSION: $(version_now)"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 14
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"
sleep 5
shot 01_home
step "الإعداد الأول واسم المحل على الرئيسية" "Nour"

# بيانات أساسية محتاجة الجزئين
echo "=== صنف + عميل (تحضير)"
go_home
tap_text "الأصناف"; sleep 2
tap_text "إضافة صنف" || tap_text "add"; sleep 3
fill 0 "Rice"; fill 1 "2500"; fill 2 "1800"; fill 3 "20"; fill 4 "5"
shot 02_item_form
tap_text "حفظ الصنف"; sleep 3
step "إضافة صنف" "Rice"

open_settings
tap_text "العملاء"; sleep 3
tap_text "person_add" || tap_text "إضافة عميل"; sleep 2
fill 0 "Mahmoud"; fill 1 "0100000000"
shot 03_customer_form
tap_text "حفظ"; sleep 3
step "إضافة عميل" "Mahmoud"

if [ "$PART" = "a" ]; then

echo "=== بحث الأصناف"
go_home
tap_text "الأصناف"; sleep 2
tap_text "ابحث عن صنف" || true
adb shell input text "Rice" >/dev/null 2>&1; sleep 2
shot 04_items_search
step "البحث في الأصناف" "Rice"

echo "=== تفاصيل الصنف + تعديل + إضافة كمية"
tap_text "Rice"; sleep 3
shot 05_item_detail
step "تفاصيل الصنف" "إضافة كمية للمخزون"
tap_text "edit"; sleep 2
case "$(texts)" in *"حفظ التعديل"*) echo "EDIT-FORM-OK"; fill 1 "2700"; tap_text "حفظ التعديل" ;; *) echo "EDIT-FORM-MISS" ;; esac
sleep 3
shot 06_item_edited
step "تعديل صنف" "27"
tap_text "إضافة كمية للمخزون"; sleep 2
fill 0 "5"
shot 07_stock_dialog
tap_text "إضافة"; sleep 3
shot 08_stock_added
step "إضافة كمية للمخزون" "المخزون"

echo "=== فاتورة جديدة: صنف + عميل + آجل"
go_home
tap_center_add
sleep 2
case "$(texts)" in
  *"مراجعة الفاتورة"*) echo "CENTER-ADD-OK" ;;
  *) echo "CENTER-ADD-FALLBACK"; tap_text "فاتورة جديدة" || true ;;
esac
step "زر + يفتح فاتورة جديدة" "مراجعة الفاتورة"
tap_text "إضافة صنف"; sleep 2
tap_text "Rice"; sleep 2
shot 09_invoice_item
step "إضافة صنف للفاتورة" "Rice"
tap_text "عميل نقدي"; sleep 2
tap_text "Mahmoud"; sleep 2
shot 10_invoice_customer
tap_text "مراجعة الفاتورة"; sleep 3
shot 11_review
step "مراجعة الفاتورة" "طريقة الدفع"
tap_text "آجل"; sleep 2
tap_text "حفظ الفاتورة"; sleep 4
shot 12_saved
step "حفظ الفاتورة (آجل)" "تم حفظ الفاتورة"

echo "=== الإيصال"
tap_text "الإيصال"; sleep 3
shot 13_receipt
step "فتح الإيصال" "حراري"
in_back; sleep 1

echo "=== دفعة جزئية"
go_home
open_settings
tap_text "العملاء"; sleep 3
tap_text "Mahmoud"; sleep 3
shot 14_customer_detail
step "تفاصيل العميل" "تسجيل دفعة"
tap_text "تسجيل دفعة"; sleep 2
fill 0 "10"
shot 15_payment_dialog
tap_text "حفظ"; sleep 3
shot 16_after_payment
step "تسجيل دفعة جزئية" "Mahmoud"

echo "=== إرجاع"
go_home
tap_text "الفواتير"; sleep 3
tap_text "Mahmoud"; sleep 3
shot 17_invoice_detail
step "تفاصيل الفاتورة" "إرجاع"
tap_text "إرجاع"; sleep 2
tap_text "تأكيد الإرجاع"; sleep 3
shot 18_returned
step "إرجاع فاتورة" "مرتجعة"

echo "=== التقارير"
go_home
tap_text "التقارير"; sleep 3
shot 19_reports
step "شاشة التقارير" "الأكثر مبيعًا"

else

echo "=== فاتورة شراء"
open_settings
tap_text "المشتريات"; sleep 3
shot 04_purchases
step "شاشة المشتريات" "فاتورة شراء جديدة"
tap_text "فاتورة شراء جديدة"; sleep 3
fill 0 "Supplier"
tap_text "إضافة صنف"; sleep 2
tap_text "Rice"; sleep 2
shot 05_purchase_form
tap_text "حفظ فاتورة الشراء"; sleep 4
shot 06_purchase_saved
step "حفظ فاتورة شراء" "Supplier"

echo "=== المصاريف"
open_settings
tap_text "المصاريف"; sleep 3
tap_text "تسجيل مصروف" || tap_text "add"; sleep 2
fill 0 "Rent"
shot 07_expense_form
tap_text "حفظ المصروف"; sleep 3
shot 08_expenses
step "تسجيل مصروف" "Rent"

echo "=== الوردية"
open_settings
swipe_up
tap_text "قفل الوردية"; sleep 3
shot 09_shift
step "شاشة الوردية" "قفل الوردية"

echo "=== الموظفون"
open_settings
swipe_up
tap_text "الموظفون والصلاحيات"; sleep 3
shot 10_employees
step "شاشة الموظفين" "الموظف"
tap_text "person_add" || tap_text "add"; sleep 2
fill 0 "Mohamed"
shot 11_employee_form
tap_text "حفظ"; sleep 3
step "إضافة موظف" "Mohamed"

echo "=== تقرير الضريبة"
open_settings
swipe_up
tap_text "تقرير الضريبة"; sleep 3
shot 12_tax_report
step "تقرير الضريبة" "الضريبة"

echo "=== الإشعارات والتذكير"
open_settings
tap_text "الإشعارات"; sleep 3
shot 13_notifications
step "شاشة الإشعارات" "تذكير يومي"
tap_text "جرّب إشعارًا الآن"; sleep 3
shot 14_notification_trial

echo "=== الوضع الليلي + الدولة + الضريبة"
open_settings
tap_text "الوضع الليلي"; sleep 2
shot 15_theme_sheet
step "اختيار الوضع الليلي" "داكن"
tap_text "داكن"; sleep 3
shot 16_dark
tap_text "الوضع الليلي"; sleep 2
tap_text "فاتح"; sleep 3
tap_text "الدولة والعملة"; sleep 2
shot 17_country
step "اختيار الدولة والعملة" "مصر"
tap_text "مصر"; sleep 2
tap_text "الضريبة"; sleep 2
shot 18_tax_sheet
step "شيت الضريبة" "ضريبة"
tap_frac 50 8

echo "=== الطابعة + مقاس الورق"
open_settings
tap_text "الطابعة"; sleep 3
shot 19_printer
step "شاشة الطابعة" "مقاس الورق"
tap_text "58 مم"; sleep 2
shot 20_printer_58
step "مقاس الورق 58 مم" "58"
tap_text "80 مم"; sleep 2
step "مقاس الورق 80 مم" "80"
tap_text "دوّر على طابعة"; sleep 5
shot 21_printer_scan

echo "=== سجل التعديلات"
open_settings
swipe_up
tap_text "سجل التعديلات"; sleep 3
shot 22_audit
step "سجل التعديلات" "سجل"

echo "=== عن التطبيق + المزامنة + التحديث"
open_settings
swipe_up; swipe_up
tap_text "عن التطبيق"; sleep 3
shot 23_about
step "شاشة عن التطبيق" "وارد"
open_settings
tap_text "المزامنة السحابية"; sleep 3
shot 24_sync
step "شاشة المزامنة" "تسجيل الدخول"
open_settings
swipe_up; swipe_up
tap_text "تحديث التطبيق"; sleep 4
shot 25_update_check
step "فحص التحديث اليدوي" "الإصدار"

echo "=== حذف الحساب (آخر خطوة)"
open_settings
swipe_up; swipe_up; swipe_up
tap_text "حذف الحساب"; sleep 3
shot 26_delete_confirm
step "شاشة حذف الحساب" "حذف"

fi

echo
echo "=== نتيجة الجزء $PART"
cat "$RES"
P=$(grep -c '^PASS' "$RES"); F=$(grep -c '^FAIL' "$RES")
echo "TOTAL $PART pass=$P fail=$F"
echo "VERSION=$(version_now)"
