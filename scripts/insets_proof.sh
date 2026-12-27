#!/usr/bin/env bash
# صور الشاشات اللي اتصلحت من مشكلة شريط تنقل النظام، على المحاكي بشريط تنقل
# بثلاث أزرار زي تليفون مينا، وفي الآخر صورة بشريط الإيماءة.
#   الاستخدام: insets_proof.sh <apk>
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/insets_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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
v=[]
for n in t.iter('node'):
    s=((n.get('text') or '').strip() or (n.get('content-desc') or '').strip()).translate(BIDI).strip()
    if s: v.append(s)
print(' | '.join(v))
PY
}

tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump; c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    sleep 2
  done
  echo "FAIL «$label»"
  return 1
}

tap_edit() {
  dump
  python3 - "$1" <<'PY2'
import sys, re, xml.etree.ElementTree as ET
idx=int(sys.argv[1])
try: t=ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
edits=[box(n) for n in t.iter('node') if 'EditText' in (n.get('class') or '') and box(n)]
if idx>=len(edits): print('NO-EDIT'); raise SystemExit(1)
b=edits[idx]; print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}

fill() {
  local idx="$1" s="$2" c
  c=$(tap_edit "$idx")
  if [ -z "$c" ] || [ "${c#NO-EDIT}" != "$c" ]; then echo "NO-FIELD $idx"; return 1; fi
  adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 1
}

swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 2; }

set_navbar() {  # 0 = ثلاث أزرار، 2 = إيماءة
  adb shell settings put secure navigation_mode "$1" >/dev/null 2>&1
  adb shell cmd overlay list >/dev/null 2>&1
  if [ "$1" = "0" ]; then
    adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
  else
    adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1
  fi
  adb shell am force-stop com.android.systemui >/dev/null 2>&1
  sleep 6
  echo "NAV-MODE=$1 (secure=$(adb shell settings get secure navigation_mode | tr -d '\r'))"
}

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
set_navbar 0

APK="${1:-build/app/outputs/flutter-apk/app-x86_64-release.apk}"
echo "=== تثبيت: $APK"
adb install -r "$APK" 2>&1 | tail -1
adb shell dumpsys package com.wared.app | tr -d '\r' | grep -m1 versionName
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
swipe_up
shot store_setup_new
echo "STORE-SCREEN: $(texts)"
tap_text "ابدأ"
sleep 4
shot home_after_setup
echo "HOME-SCREEN: $(texts)"

echo "=== الإعدادات: الشيتات الأولى (من غير تمرير)"
adb shell input tap 108 216
sleep 3
shot settings_top
echo "=== شيت العملة (آخر صف)"
tap_text "الدولة والعملة"
sleep 3
shot country_sheet
echo "COUNTRY-SHEET: $(texts)"
adb shell input tap 540 300
sleep 2

echo "=== شيت الوضع الليلي"
tap_text "الوضع الليلي"
sleep 3
shot theme_sheet
echo "THEME-SHEET: $(texts)"
adb shell input tap 540 300
sleep 2

echo "=== شيت الضريبة"
tap_text "الضريبة"
sleep 3
shot tax_sheet
echo "TAX-SHEET: $(texts)"
adb shell input tap 540 300
sleep 2

echo "=== آخر الإعدادات"
swipe_up; swipe_up; swipe_up
shot settings_bottom
echo "SETTINGS-BOTTOM: $(texts)"

echo "=== الموظفون"
tap_text "الموظفون والصلاحيات"
sleep 3
shot employees
echo "EMPLOYEES: $(texts)"
adb shell input keyevent 4
sleep 2

echo "=== عن التطبيق (آخر الصفحة)"
swipe_up; swipe_up
tap_text "عن التطبيق"
sleep 3
for _i in 1 2 3 4 5 6; do swipe_up; done
shot about_bottom
echo "ABOUT-BOTTOM: $(texts)"

echo "=== شريط الإيماءة: نفس شاشة الإعدادات"
set_navbar 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 6
adb shell input tap 108 216
sleep 3
swipe_up; swipe_up; swipe_up
shot settings_bottom_gesture

echo "=== شريط ثلاث أزرار: كل زر في الشريط بيفتح شاشته، وزر + بيفتح فاتورة جديدة"
set_navbar 0
adb shell am force-stop com.wared.app >/dev/null 2>&1
sleep 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
tab_check() {
  local label="$1" want="$2"
  tap_text "$label"
  sleep 3
  local t; t=$(texts)
  case "$t" in
    *"$want"*) echo "TAB-OK $label"; return 0 ;;
    *) echo "TAB-FAIL $label — SCREEN: $t"; return 1 ;;
  esac
}
TABS_OK=0
tab_check "الفواتير" "الفواتير" && TABS_OK=$((TABS_OK+1)); shot tab_invoices
tab_check "الأصناف" "الأصناف" && TABS_OK=$((TABS_OK+1)); shot tab_items
tab_check "التقارير" "التقارير" && TABS_OK=$((TABS_OK+1)); shot tab_reports
tab_check "الرئيسية" "صباح الخير" || tab_check "الرئيسية" "مساء الخير"
case "$(texts)" in *"صباح الخير"*|*"مساء الخير"*) TABS_OK=$((TABS_OK+1)) ;; esac
shot tab_home

# زر + في النص: مركزه على ارتفاع ٤٦ نقطة من تحت
size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
dpi=$(adb shell wm density 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
x=$(( ${w%.*} / 2 ))
y=$(python3 -c "print(int(${h%.*} - 46*float('${dpi:-420}')/160))")
echo "TAP center-add -> $x $y"
adb shell input tap "$x" "$y"
sleep 4
shot center_add
CENTER=0
case "$(texts)" in *"فاتورة جديدة"*) CENTER=1; echo "CENTER-ADD-OK" ;; *) echo "CENTER-ADD-FAIL: $(texts)" ;; esac

echo "=== الصور: $(ls screenshots/insets_*.png 2>/dev/null | wc -l)"
echo "=== NAV-RESULT tabs_ok=$TABS_OK/4 center_add=$CENTER"
ls -la screenshots | tail -20
