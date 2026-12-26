#!/usr/bin/env bash
# فحص وظائف التطبيق على محاكي حقيقي: إشعارات، مشتريات، إيصال PDF/مشاركة، استعادة كلمة السر، تأكيد الإيميل.
set +e
# إخفاء نوافذ ANR/الانهيار: نافذة «Pixel Launcher isn't responding» كانت بتمنع
# كل اللمسات في الرن السابق (كل خطوة كانت بترجع FAIL وSCREEN-NOW = نفس النافذة).
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
# إيقاف الأنيميشن — بيسرّع uiautomator dump ويمنع الشاشات النص-فاضية
adb shell settings put global window_animation_scale 0 >/dev/null 2>&1
adb shell settings put global transition_animation_scale 0 >/dev/null 2>&1
adb shell settings put global animator_duration_scale 0 >/dev/null 2>&1
mkdir -p screenshots
N=0
shot() {
  N=$((N+1))
  local f="screenshots/s$(printf %02d "$N")_$1.png"
  for _k in 1 2 3; do
    adb exec-out screencap -p > "$f" 2>/dev/null
    if [ -s "$f" ]; then break; fi
    sleep 2
  done
  echo "SHOT $(printf %02d "$N") $1 ($(stat -c%s "$f" 2>/dev/null) bytes)"
}
dump_once() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  grep -q "<hierarchy" /tmp/ui.xml 2>/dev/null
}
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  for _i in 1 2 3; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q 'text="[^"]' /tmp/ui.xml 2>/dev/null; then return 0; fi
    sleep 1
  done
  if grep -q "<hierarchy" /tmp/ui.xml 2>/dev/null; then return 0; fi
  echo "DUMP-FAIL"; return 1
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
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want): out(n); raise SystemExit(0)
for n in nodes:
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))): out(n); raise SystemExit(0)
raise SystemExit(1)
PY
}
tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump; c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    dismiss_dialog
    sleep 1
  done
  echo "FAIL «$label»"; echo "SCREEN-NOW: $(texts)"; return 1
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
  echo "MISS region($*)"; return 1
}
# نوافذ النظام المزعجة: ANR بتاع اللانشر أو إذن الإشعارات
dismiss_dialog() {
  local c label
  dump_once || return 0
  for label in "Wait" "Close app" "Allow" "السماح"; do
    if grep -q "$label" /tmp/ui.xml 2>/dev/null; then
      c=$(center_of "$label")
      if [ -n "$c" ]; then echo "DISMISS $label $c"; adb shell input tap $c; sleep 2; return 0; fi
    fi
  done
  return 0
}
back() { adb shell input keyevent 4; sleep 2; }
wait_app() {
  for i in $(seq 1 25); do
    if adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus.*com.wared.app"; then echo "APP IN FOREGROUND"; return 0; fi
    sleep 1
  done
  echo "APP NOT IN FOREGROUND"; adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus" | head -2
  return 1
}
start_app() {
  adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
  adb shell am force-stop com.wared.app
  adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
  sleep 8
  dismiss_dialog
  wait_app
  dismiss_dialog
}
check() { if echo "$1" | grep -q "$2"; then echo "CHECK-OK $2"; else echo "CHECK-MISS $2"; fi; }
applog() { echo "APPLOG: $(adb logcat -d 2>/dev/null | grep -aE 'FLUTTER-ERROR|ZONE-ERROR|notif show|notif shown|FCM token|notifications init failed' | tail -8 | tr '\n' ' ' | cut -c1-700)"; }

# زر عام: أقل عنصر قابل للضغط فيه نص (الزر الأساسي عادةً تحت)
tap_bottom_button() {
  local c
  dump
  c=$(python3 - <<'PYBT'
import re, xml.etree.ElementTree as ET
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
best=None
for n in t.iter('node'):
    if n.get('clickable') != 'true': continue
    txt = (n.get('text') or n.get('content-desc') or '').strip()
    if not txt: continue
    m = re.findall(r'\d+', n.get('bounds') or '')
    if len(m)!=4: continue
    a,b,cc,d = map(int,m)
    if best is None or b > best[1]: best=((a+cc)//2,(b+d)//2)
if best: print(f'{best[0]} {best[1]}'); raise SystemExit(0)
raise SystemExit(1)
PYBT
)
  if [ -n "$c" ]; then echo "TAP-BOTTOM $c"; adb shell input tap $c; sleep 2; return 0; fi
  return 1
}

echo "########## قسم ٠: أول تشغيل لمستخدم جديد (تثبيت نظيف)"
adb uninstall com.wared.app >/dev/null 2>&1
adb shell pm clear com.wared.app >/dev/null 2>&1
adb install build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 7
dismiss_dialog
shot 00a_first_screen
echo "FIRST-SCREEN: $(texts)"
for k in 1 2 3 4; do
  tap_bottom_button || break
  sleep 3
  dismiss_dialog
  shot "00$(printf %s "$k")_step_$k"
  echo "STEP-$k: $(texts)"
done

echo "########## تثبيت"
adb install -r build/app/outputs/flutter-apk/app-debug.apk

echo "########## قسم ١: الإشعارات"
start_app
tap_text "settings"
tap_text "الإشعارات"
sleep 2
dismiss_dialog
sleep 1
shot 01_notifications
T=$(texts); echo "NOTIF-SCREEN: $T"
echo "LOG-TOKEN: $(adb logcat -d 2>/dev/null | grep -m1 'FCM-TOKEN=' | cut -c1-220)"
tap_text "جرّب إشعار"
sleep 5
applog
adb shell cmd statusbar expand-notifications
sleep 4
shot 02_notification_shade
echo "SHADE: $(texts)"
adb shell cmd statusbar collapse
sleep 2
tap_text "تذكير يومي"
sleep 3
shot 03_daily_reminder
echo "REMINDER: $(texts)"
back

echo "--- إعدادات الطابعة"
tap_text "settings"
tap_text "الطابعة"
sleep 3
shot 03b_printer_settings
echo "PRINTER-SCREEN: $(texts)"
tap_text "٥٨ مم"
sleep 2
shot 03c_printer_58
echo "PRINTER-58: $(texts)"
tap_text "٨٠ مم"
sleep 2
back
sleep 1

echo "########## قسم ٢: المشتريات"
start_app
tap_text "settings"
tap_text "المشتريات"
sleep 2
shot 04_purchases_empty
echo "PURCHASES-EMPTY: $(texts)"
applog
tap_text "فاتورة شراء جديدة"
sleep 2
shot 05_new_purchase
echo "NEW-PURCHASE: $(texts)"
applog
echo "FLUTTERLOG: $(adb logcat -d 2>/dev/null | grep -a 'flutter :' | tail -25 | tr '\n' ' ' | cut -c1-1200)"
tap_text "إضافة صنف"
sleep 3
shot 06_picker
echo "PICKER: $(texts)"
tap_text "زيت عافية"
sleep 3
tap_text "إضافة صنف"
sleep 3
tap_text "سكر"
sleep 3
shot 07_lines
echo "LINES: $(texts)"
tap_text "حفظ فاتورة الشراء"
sleep 6
shot 08_purchases_after
T=$(texts); echo "PURCHASES-AFTER: $T"
check "$T" "المشتريات"
back
back
tap_text "الأصناف"
sleep 3
shot 09_items_after
echo "ITEMS-AFTER: $(texts)"

echo "########## قسم ٣: الإيصال PDF + المشاركة"
start_app
tap_text "receipt_long"
tap_text "محمود عبد الله"
tap_text "الإيصال"
sleep 3
shot 10_receipt
T=$(texts); echo "RECEIPT: $T"
check "$T" "PDF"
tap_text "حفظ نسخة"
sleep 7
shot 11_pdf_saved
echo "SAVE: $(texts)"
PDF=$(adb shell run-as com.wared.app ls -t app_flutter 2>/dev/null | tr -d "\r" | grep -m1 "pdf$")
echo "PDF-FILE: $PDF"
if [ -n "$PDF" ]; then
  adb exec-out run-as com.wared.app cat "app_flutter/$PDF" > "screenshots/receipt_export.pdf" 2>/dev/null
  echo "PDF-BYTES: $(stat -c%s screenshots/receipt_export.pdf 2>/dev/null)"
fi
echo "--- أوامر الطابعة الحرارية (من غير طابعة حقيقية)"
adb shell input swipe 540 1900 540 700 250
sleep 1
adb shell input swipe 540 1900 540 900 250
sleep 1
tap_text "حفظ أوامر الطابعة (فحص)"
sleep 5
shot 12_escpos_dump
echo "ESCPOS-LOG: $(adb logcat -d 2>/dev/null | grep -a 'ESCPOS-BYTES' | tail -2 | tr '\n' ' ' | cut -c1-200)"
for f in $(adb shell run-as com.wared.app ls app_flutter 2>/dev/null | tr -d "\r" | grep "escpos$"); do
  echo "ESCPOS-FILE: $f"
  adb exec-out run-as com.wared.app cat "app_flutter/$f" > "screenshots/$f" 2>/dev/null
  echo "ESCPOS-BYTES-ON-DISK: $f $(stat -c%s screenshots/$f 2>/dev/null)"
done
echo "--- زر الطباعة على طابعة بلوتوث (المحاكي مفيهوش بلوتوث)"
tap_text "طباعة الإيصال"
sleep 5
shot 13_print_no_printer
echo "PRINT-THERMAL: $(texts)"
echo "--- الطباعة عبر النظام"
tap_text "طباعة عبر النظام (واي فاي)"
sleep 8
shot 14_system_print
echo "PRINT-SYSTEM: $(texts)"
back
sleep 2
tap_text "مشاركة الإيصال"
sleep 7
shot 15_share_sheet
echo "SHARE: $(texts)"
back
sleep 2

echo "########## قسم ٤: الدخول وإنشاء الحساب (إحداثيات ثابتة — الشاشة ثابتة)"
start_app
tap_text "settings"
tap_text "المزامنة السحابية"
sleep 3
shot 13_signin_design2
echo "SIGNIN-DESIGN2: $(texts)"

echo "--- الصفحات القانونية جوه التطبيق"
tap_text "سياسة الخصوصية" || adb shell input tap 200 1450
sleep 3
shot 13e_privacy
echo "PRIVACY: $(texts)"
back
sleep 2
tap_text "شروط الاستخدام" || adb shell input tap 420 1450
sleep 3
shot 13f_terms
echo "TERMS: $(texts)"
back
sleep 2

echo "--- الدخول بحساب جوجل (هل بيكمّل فعلاً؟)"
tap_text "الدخول بحساب جوجل" || adb shell input tap 540 1100
sleep 12
shot 14b_google
echo "GOOGLE: $(texts)"
applog
back
sleep 3
shot 14c_google_after
echo "GOOGLE-AFTER: $(texts)"

echo "--- استعادة كلمة السر"
tap_text "الإيميل" || adb shell input tap 540 470
sleep 1
adb shell input text "mina.qa.wared@example.com"
adb shell input keyevent 4
sleep 1
shot 14_signin_filled
echo "SIGNIN-FILLED: $(texts)"
tap_text "نسيت كلمة السر" || adb shell input tap 300 720
sleep 8
shot 15_reset_notice
echo "RESET: $(texts)"
sleep 1

echo "--- إنشاء حساب"
tap_text "إنشاء حساب جديد" || adb shell input tap 540 1180
sleep 3
shot 16_signup
echo "SIGNUP-SCREEN: $(texts)"
tap_text "الإيميل" || adb shell input tap 540 470
sleep 1
adb shell input text "wnew$(date +%s)@example.com"
adb shell input keyevent 4
sleep 1
tap_text "كلمة السر" || adb shell input tap 540 610
sleep 1
adb shell input text "Wared!2026qa"
adb shell input keyevent 4
sleep 1
shot 17_signup_filled
echo "SIGNUP-FILLED: $(texts)"
tap_text "إنشاء حساب" || adb shell input tap 540 800
sleep 12
shot 18_signup_after
echo "SIGNUP-AFTER: $(texts)"
applog

echo "########## قسم ٤ب: الرجوع خطوة خطوة (زر الرجوع)"
start_app
shot 30_back_home
adb shell input keyevent 4
sleep 2
shot 31_back_home_confirm
echo "BACK-HOME: $(texts)"
# نلغي الخروج ونكمّل
tap_text "كمّل شغل"
sleep 2
# الرئيسية → فاتورة جديدة
tap_text "فاتورة"
sleep 2
tap_text "فاتورة جديدة"
sleep 3
shot 32_in_new_invoice
adb shell input keyevent 4
sleep 2
shot 33_back_from_new_invoice
echo "BACK1: $(texts)"
tap_text "الأصناف"
sleep 2
adb shell input keyevent 4
sleep 2
shot 34_back_from_items
echo "BACK2: $(texts)"
tap_text "settings"
sleep 2
tap_text "الطابعة"
sleep 3
shot 35_printer
adb shell input keyevent 4
sleep 2
shot 36_back_from_printer
echo "BACK3: $(texts)"
adb shell input keyevent 4
sleep 2
shot 37_back_from_settings
echo "BACK4: $(texts)"

echo "########## قسم ٤ج: قياس التقطيع (إطارات الشاشة)"
adb shell dumpsys gfxinfo com.wared.app reset >/dev/null 2>&1
for i in 1 2 3 4 5; do adb shell input swipe 540 1800 540 700 180; sleep 1; done
sleep 2
adb shell dumpsys gfxinfo com.wared.app > screenshots/gfxinfo.txt 2>/dev/null
echo "GFX-RAW-BYTES: $(stat -c%s screenshots/gfxinfo.txt 2>/dev/null)"
echo "GFX: $(grep -aE 'Total frames|Janky frames|percentile' screenshots/gfxinfo.txt | head -8 | tr '\n' ' ' | cut -c1-500)"

echo "########## قسم ٥: نفس الفاتورة بالسعودية (ريال + 15%)"
start_app
tap_text "settings"
tap_text "الدولة والعملة"
sleep 3
shot 17_country_picker
echo "COUNTRY-PICKER: $(texts)"
tap_text "السعودية"
sleep 4
shot 18_country_sa
start_app
tap_text "receipt_long"
tap_text "محمود عبد الله"
tap_text "الإيصال"
sleep 3
shot 19_receipt_sa
echo "RECEIPT-SA: $(texts)"
tap_text "حفظ نسخة"
sleep 7
shot 20_pdf_saved_sa
PDF2=$(adb shell run-as com.wared.app ls -t app_flutter 2>/dev/null | tr -d "\r" | grep -m1 "pdf$")
if [ -n "$PDF2" ]; then
  adb exec-out run-as com.wared.app cat "app_flutter/$PDF2" > "screenshots/receipt_sa.pdf" 2>/dev/null
  echo "PDF-SA-BYTES: $(stat -c%s screenshots/receipt_sa.pdf 2>/dev/null)"
fi
echo "صور: $(ls screenshots/s*.png 2>/dev/null | wc -l)"

echo "########## قسم ٤ج: حذف الحساب وكل البيانات (المسار الحقيقي)"
start_app
tap_text "settings"
sleep 2
adb shell input swipe 540 1600 540 400 300
sleep 1
adb shell input swipe 540 1600 540 400 300
sleep 2
shot 40_settings_bottom
echo "SETTINGS-BOTTOM: $(texts)"
tap_text "حذف الحساب وكل البيانات" || adb shell input tap 540 1500
sleep 3
shot 41_delete_dialog1
echo "DELETE-DIALOG1: $(texts)"
tap_text "متابعة" || adb shell input tap 700 1300
sleep 2
shot 42_delete_dialog2
echo "DELETE-DIALOG2: $(texts)"
tap_text "حذف نهائي" || adb shell input tap 700 1300
sleep 8
shot 43_delete_done
echo "DELETE-DONE: $(texts)"
applog
