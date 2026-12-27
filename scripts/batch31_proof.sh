#!/usr/bin/env bash
# إثبات دفعة 31 على محاكي حقيقي (نسخة 1.0.8):
#   ١) الخصم على الفاتورة: نسبة ١٠٪ → يظهر في الفاتورة، والمراجعة، والإيصال.
#   ٢) آخر بطاقة في التقارير بقت فوق شريط التنقل.
#   ٣) المزامنة متصلة بعد إعادة فتح التطبيق (مفيش «سجل الدخول أولاً») + المزامنة التلقائية + زر تنزيل البيانات.
#   ٤) كشف الدولة: تثبيت جديد على جهاز سعودي → السعودية و«المستحق عليك» و«ر.س».
# الاستخدام: batch31_proof.sh <apk>
set +e
mkdir -p screenshots
N=0
RES=screenshots/results31.txt
: > "$RES"

shot() { N=$((N+1)); local f="screenshots/b31_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $(printf %02d "$N") $1"; return 0; }; sleep 2; done; echo "SHOT-FAIL $1"; }

dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  if [ "$(adb get-state 2>/dev/null | tr -d '\r')" != "device" ]; then
    echo "DEVICE-GONE: waiting" >&2
    timeout 90 adb wait-for-device >/dev/null 2>&1
    sleep 5
  fi
  local _i OUT
  for _i in $(seq 1 6); do
    OUT=$(adb shell uiautomator dump /sdcard/ui.xml 2>&1 | tr -d '\r' | tail -1)
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    # شجرة فاضية (روت بس) مش دامب صالح — بنعيد
    if grep -q 'text="[^"]' /tmp/ui.xml 2>/dev/null || grep -q 'content-desc="[^"]' /tmp/ui.xml 2>/dev/null; then
      return 0
    fi
    echo "DUMP-RETRY $_i: $OUT" >&2
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
    sleep 2
  done
  return 1
}

texts() {
  dump >/dev/null || { echo "NO-DUMP"; return 1; }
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

tap_text() { local l="$1" c; for i in 1 2 3 4 5; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 2; done; echo "MISS «$l»"; return 1; }
has() { case "$1" in *"$2"*) return 0;; *) return 1;; esac; }
rec() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }
wait_text() { local l="$1" n="${2:-12}" i; for i in $(seq 1 "$n"); do has "$(texts)" "$l" && return 0; sleep 2; done; return 1; }

# آخر EditText على الشاشة (الشيت بيفتح من تحت)
tap_edit_last() {
  dump >/dev/null
  python3 - <<'PY2'
import re, xml.etree.ElementTree as ET
try: t=ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
e=[box(n) for n in t.iter('node') if 'EditText' in (n.get('class') or '') and box(n)]
if not e: print('NO-EDIT'); raise SystemExit(1)
b=max(e, key=lambda b:(b[1]+b[3]))
print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}
tap_edit_i() {
  dump >/dev/null
  python3 - "$1" <<'PY3'
import sys, re, xml.etree.ElementTree as ET
i=int(sys.argv[1])
try: t=ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
e=[box(n) for n in t.iter('node') if 'EditText' in (n.get('class') or '') and box(n)]
if i>=len(e): print('NO-EDIT'); raise SystemExit(1)
b=e[i]; print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY3
}
kbd_hide() { adb shell dumpsys input_method 2>/dev/null | tr -d '\r' | grep -q "mInputShown=true" && { adb shell input keyevent 4 >/dev/null 2>&1; sleep 1; }; }
fill_at() { local c="$1" s="$2"; [ -z "$c" ] && return 1; [ "${c#NO-EDIT}" != "$c" ] && return 1; adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1; kbd_hide; }
fill() { fill_at "$(tap_edit_i "$1")" "$2"; }
fill_last() { fill_at "$(tap_edit_last)" "$1"; }
tap_frac() { local fx="$1" fy="$2" size w h; size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); w=$(echo "$size"|cut -dx -f1); h=$(echo "$size"|cut -dx -f2); adb shell input tap $(( ${w%.*}*fx/100 )) $(( ${h%.*}*fy/100 )); sleep 2; }
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 1; }
go_home() { local i; for i in 1 2 3; do tap_text "الرئيسية" && return 0; adb shell input keyevent 4 >/dev/null 2>&1; sleep 1; done; }
open_settings() { local i size w h; size=$(adb shell wm size 2>/dev/null | tr -d "\r" | awk -F": " "{print \$2}"); w=$(echo "$size"|cut -dx -f1); h=$(echo "$size"|cut -dx -f2); for i in 1 2 3 4; do adb shell input tap $(( ${w%.*}/8 )) $(( ${h%.*}/12 )); sleep 2; has "$(texts)" "المزامنة السحابية" && return 0; tap_text "settings" >/dev/null 2>&1; sleep 2; has "$(texts)" "المزامنة السحابية" && return 0; sleep 1; done; echo "SETTINGS-MISS"; return 1; }
open_sync() { open_settings || return 1; local i T; for i in 1 2 3; do tap_text "المزامنة السحابية" >/dev/null 2>&1; sleep 2; T=$(texts); case "$T" in *"زامن الآن"*|*"إنشاء حساب"*|*"متصل"*|*"نسخة على السحابة"*) return 0;; esac; sleep 2; done; echo "SYNC-MISS"; return 1; }
set_locale() { adb root >/dev/null 2>&1; sleep 2; adb shell setprop persist.sys.locale "$1" >/dev/null 2>&1; adb shell settings put system system_locales "$1" >/dev/null 2>&1; adb shell setprop ctl.restart zygote >/dev/null 2>&1; sleep 25; timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'; sleep 5; }
nav_check() {
  local _t
  for _t in 1 2 3 4 5; do
    dump >/dev/null || { sleep 2; continue; }
    grep -q "الرئيسية" /tmp/ui.xml 2>/dev/null && break
    sleep 2
  done
  python3 - <<'PY'
import re, xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit(1)
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
nav_labels={'الرئيسية','الفواتير','الأصناف','التقارير'}
nav_top=None
for n in t.iter('node'):
    if norm(n.get('text')) in nav_labels:
        b=box(n)
        if b: nav_top=b[1] if nav_top is None else min(nav_top,b[1])
if nav_top is None:
    print('NO-NAV'); raise SystemExit(1)
content_bottom=0
for n in t.iter('node'):
    b=box(n)
    if not b: continue
    if norm(n.get('text')) in nav_labels: continue
    if b[1] < nav_top-8 and b[3] > content_bottom: content_bottom=b[3]
print(f'{content_bottom} {nav_top}')
PY
}

APK="$1"

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 5

echo "=== ٠) تثبيت وضبط المحل"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_text "ابدأ" 15 || wait_text "تخطي" 5
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"
sleep 5
shot 01_home
T=$(texts); echo "HOME: $T"
has "$T" "الرئيسية" && rec "التطبيق فتح على الرئيسية بعد الضبط" "PASS" || rec "التطبيق فتح على الرئيسية بعد الضبط" "FAIL — $T"

echo "=== ١) صنف للفاتورة"
tap_text "الأصناف"; sleep 2
tap_text "إضافة صنف"; sleep 3
fill 0 "Rice"; fill 1 "10000"; fill 2 "7000"; fill 3 "50"; fill 4 "5"
tap_text "حفظ الصنف"; sleep 3
T=$(texts); echo "ITEMS: $T"
has "$T" "Rice" && rec "إضافة صنف جديد" "PASS" || rec "إضافة صنف جديد" "FAIL — $T"

echo "=== ٢) الخصم على الفاتورة"
go_home
tap_text "فاتورة جديدة"; sleep 3
tap_text "إضافة صنف"; sleep 3
tap_text "Rice"; sleep 2
shot 02_invoice_item
tap_text "إضافة خصم" || tap_text "تعديل الخصم"; sleep 3
shot 03_discount_sheet
T=$(texts); echo "SHEET: $T"
has "$T" "الخصم على الفاتورة" && rec "شيت الخصم بيفتح" "PASS" || rec "شيت الخصم بيفتح" "FAIL — $T"
tap_text "نسبة %"; sleep 1
fill_last "10"
shot 04_discount_value
tap_text "تطبيق الخصم"; sleep 3
shot 05_discount_applied
T=$(texts); echo "INVOICE: $T"
has "$T" "الخصم" && rec "الخصم بيظهر في الفاتورة" "PASS" || rec "الخصم بيظهر في الفاتورة" "FAIL — $T"
has "$T" "10%" && rec "الخصم محسوب كنسبة ١٠٪" "PASS" || rec "الخصم محسوب كنسبة ١٠٪" "FAIL — $T"
tap_text "مراجعة الفاتورة"; sleep 3
shot 06_review
T=$(texts); echo "REVIEW: $T"
has "$T" "الخصم" && rec "الخصم في شاشة المراجعة" "PASS" || rec "الخصم في شاشة المراجعة" "FAIL — $T"
tap_text "حفظ الفاتورة"; sleep 5
shot 07_saved
T=$(texts); echo "SAVED: $T"
has "$T" "تم حفظ الفاتورة" && rec "حفظ الفاتورة بالخصم" "PASS" || rec "حفظ الفاتورة بالخصم" "FAIL — $T"
tap_text "الإيصال الحراري"; sleep 4
shot 08_receipt
T=$(texts); echo "RECEIPT: $T"
has "$T" "الخصم" && rec "الخصم في الإيصال" "PASS" || rec "الخصم في الإيصال" "FAIL — $T"

echo "=== ٣) آخر بطاقة في التقارير فوق شريط التنقل"
go_home
tap_text "التقارير"; sleep 3
for k in 1 2 3 4 5; do swipe_up; done
adb shell input tap 360 100 >/dev/null 2>&1; sleep 2
shot 09_reports_bottom
R=$(nav_check); echo "NAV[التقارير]=$R"
CB=$(echo "$R" | awk '{print $1}'); NT=$(echo "$R" | awk '{print $2}')
if [ -n "$CB" ] && [ -n "$NT" ] && [ "$CB" -le "$NT" ]; then rec "آخر بطاقة في التقارير فوق شريط التنقل" "PASS"; else rec "آخر بطاقة في التقارير فوق شريط التنقل" "FAIL — content=$CB nav=$NT"; fi

echo "=== ٤) المزامنة بعد إعادة الفتح"
go_home
open_sync || true
tap_text "إنشاء حساب" || true; sleep 2
fill 0 "wared31$(date +%s)@example.com"; fill 1 "Wared2026qa"
tap_text "إنشاء حساب"; sleep 20
shot 10_sync_after_signup
T=$(texts); echo "SYNC-SIGNUP: $T"
adb shell am force-stop com.wared.app >/dev/null 2>&1
sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
go_home
open_sync || true
shot 11_sync_after_restart
T=$(texts); echo "SYNC-RESTART: $T"
case "$T" in
  *"سجل الدخول أولاً"*) rec "المزامنة متصلة بعد إعادة الفتح" "FAIL — $T" ;;
  *"متصل"*) rec "المزامنة متصلة بعد إعادة الفتح" "PASS" ;;
  *) rec "المزامنة متصلة بعد إعادة الفتح" "FAIL — $T" ;;
esac
has "$T" "المزامنة التلقائية" && rec "خيار المزامنة التلقائية موجود" "PASS" || rec "خيار المزامنة التلقائية موجود" "FAIL — $T"
has "$T" "تنزيل نسخة من بياناتي" && rec "زر تنزيل نسخة من البيانات موجود" "PASS" || rec "زر تنزيل نسخة من البيانات موجود" "FAIL — $T"
tap_text "زامن الآن" || true; sleep 14
shot 12_sync_now
T=$(texts); echo "SYNC-NOW: $T"
case "$T" in
  *"تمت المزامنة بنجاح"*) rec "المزامنة اليدوية بتطلع شاشة نجاح" "PASS" ;;
  *"لم تكتمل المزامنة"*) rec "المزامنة اليدوية بتطلع شاشة نجاح" "FAIL — $T" ;;
  *) rec "المزامنة اليدوية بتطلع شاشة نجاح" "UNPROVEN — $T" ;;
esac

echo "=== ٥) كشف الدولة: جهاز سعودي"
set_locale ar-SA
adb shell svc power stayon true >/dev/null 2>&1
adb uninstall com.wared.app >/dev/null 2>&1
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_text "ابدأ" 15 || wait_text "تخطي" 5
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "0500000000"; fill 2 "Riyadh"
tap_text "ابدأ"; sleep 6
shot 13_sa_home
T=$(texts); echo "SA-HOME: $T"
has "$T" "المستحق عليك" && rec "كشف الدولة على جهاز سعودي: صياغة سعودية" "PASS" || rec "كشف الدولة على جهاز سعودي: صياغة سعودية" "FAIL — $T"
has "$T" "ر.س" && rec "كشف الدولة على جهاز سعودي: العملة ر.س" "PASS" || rec "كشف الدولة على جهاز سعودي: العملة ر.س" "FAIL — $T"

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES"); U=$(grep -c '|UNPROVEN' "$RES")
echo "fails=$F unproven=$U"
[ "$F" = "0" ] && echo "BATCH31-PROOF-OK" || echo "BATCH31-PROOF-FAILED"
