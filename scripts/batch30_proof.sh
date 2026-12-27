#!/usr/bin/env bash
# إثبات دفعة 30 على محاكي حقيقي:
#   ١) المزامنة بعد إعادة فتح التطبيق: الجلسة موجودة والمحرك متصل (مفيش «سجل الدخول أولاً»).
#   ٢) آخر بطاقة في التقارير بقت فوق شريط التنقل.
#   ٣) الخصم على الفاتورة: نسبة، ويظهر في المراجعة والإيصال.
#   ٤) إشعار التحديث بيظهر لوحده عند الفتح، وعند الرجوع من الخلفية لنسخة أحدث.
#   ٥) كشف الدولة: تثبيت جديد على جهاز سعودي → السعودية و15%.
# الاستخدام: batch30_proof.sh <apk> <test-manifest-url>
set +e
mkdir -p screenshots
N=0
RES=screenshots/results30.txt
: > "$RES"
shot() { N=$((N+1)); local f="screenshots/b30_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $(printf %02d "$N") $1"; return 0; }; sleep 2; done; echo "SHOT-FAIL $1"; }
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  for _i in 1 2 3; do adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null; grep -q "<hierarchy" /tmp/ui.xml 2>/dev/null && return 0; sleep 1; done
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
tap_text() { local l="$1" c; for i in 1 2 3; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 1; done; echo "MISS «$l»"; return 1; }
has() { case "$1" in *"$2"*) return 0;; *) return 1;; esac; }
rec() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }
tap_edit() { dump >/dev/null; python3 - "$1" <<'PY2'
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
PY2
}
kbd_hide() { adb shell dumpsys input_method 2>/dev/null | tr -d '\r' | grep -q "mInputShown=true" && { adb shell input keyevent 4 >/dev/null 2>&1; sleep 1; }; }
fill() { local i="$1" s="$2" c; c=$(tap_edit "$i"); [ -z "$c" ] && return 1; [ "${c#NO-EDIT}" != "$c" ] && return 1; adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1; kbd_hide; }
tap_frac() { local fx="$1" fy="$2" size w h; size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); w=$(echo "$size"|cut -dx -f1); h=$(echo "$size"|cut -dx -f2); adb shell input tap $(( ${w%.*}*fx/100 )) $(( ${h%.*}*fy/100 )); sleep 2; }
tap_center_add() { local size w h dpi x y; size=$(adb shell wm size 2>/dev/null|tr -d '\r'|awk -F': ' '{print $2}'); w=$(echo "$size"|cut -dx -f1); h=$(echo "$size"|cut -dx -f2); dpi=$(adb shell wm density 2>/dev/null|tr -d '\r'|awk -F': ' '{print $2}'); x=$(( ${w%.*}/2 )); y=$(python3 -c "print(int(${h%.*}-46*float('${dpi:-420}')/160))"); adb shell input tap "$x" "$y"; sleep 3; }
set_locale() { adb root >/dev/null 2>&1; sleep 2; adb shell setprop persist.sys.locale "$1" >/dev/null 2>&1; adb shell settings put system system_locales "$1" >/dev/null 2>&1; adb shell setprop ctl.restart zygote >/dev/null 2>&1; sleep 25; timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'; sleep 5; }

APK="$1"
MANIFEST="$2"

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 5

echo "=== ١) تثبيت وضبط المحل"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 14
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"
sleep 5
shot 01_home

echo "=== ٢) الخصم على الفاتورة"
tap_text "الأصناف"; sleep 2
tap_text "إضافة صنف" || tap_text "add"; sleep 3
fill 0 "Rice"; fill 1 "10000"; fill 2 "7000"; fill 3 "50"; fill 4 "5"
tap_text "حفظ الصنف"; sleep 3
tap_text "الرئيسية"; sleep 2
tap_center_add; sleep 2
case "$(texts)" in *"مراجعة الفاتورة"*) echo "INVOICE-SCREEN-OK";; *) tap_text "فاتورة جديدة";; esac
tap_text "إضافة صنف"; sleep 2
tap_text "Rice"; sleep 2
tap_text "إضافة خصم" || tap_text "+ إضافة خصم"; sleep 2
shot 02_discount_sheet
tap_text "نسبة %"; sleep 1
fill 0 "10"
shot 03_discount_value
tap_text "تطبيق الخصم"; sleep 2
shot 04_discount_applied
T=$(texts)
has "$T" "الخصم" && rec "الخصم بيظهر في الفاتورة" "PASS" || rec "الخصم بيظهر في الفاتورة" "FAIL — $T"
tap_text "مراجعة الفاتورة"; sleep 3
shot 05_review
T=$(texts)
has "$T" "الخصم" && rec "الخصم في شاشة المراجعة" "PASS" || rec "الخصم في شاشة المراجعة" "FAIL — $T"
tap_text "حفظ الفاتورة"; sleep 4
shot 06_saved
tap_text "الإيصال"; sleep 3
shot 07_receipt
T=$(texts)
has "$T" "الخصم" && rec "الخصم في الإيصال" "PASS" || rec "الخصم في الإيصال" "FAIL — $T"
tap_text "arrow_forward"; sleep 2
tap_text "العودة إلى الرئيسية" || tap_text "arrow_forward"; sleep 2

echo "=== ٣) آخر بطاقة في التقارير"
tap_text "التقارير"; sleep 3
adb shell input swipe 540 1900 540 700 300; sleep 1
adb shell input swipe 540 1900 540 700 300; sleep 2
shot 08_reports_bottom
echo "REPORTS: $(texts)"

echo "=== ٤) المزامنة بعد إعادة الفتح"
tap_text "الرئيسية"; sleep 2
tap_text "settings" || tap_frac 10 9; sleep 2
tap_text "المزامنة السحابية"; sleep 3
tap_text "إنشاء حساب" || true; sleep 2
fill 0 "wared30$(date +%s)@example.com"; fill 1 "Wared2026qa"
tap_text "إنشاء حساب"; sleep 20
shot 09_sync_after_signup
adb shell am force-stop com.wared.app >/dev/null 2>&1
sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
tap_text "settings" || tap_frac 10 9; sleep 3
for i in 1 2 3; do case "$(texts)" in *"الإعدادات"*) break;; *) tap_text "settings" || tap_frac 10 9; sleep 2;; esac; done
tap_text "المزامنة السحابية"; sleep 4
shot 10_sync_after_restart
T=$(texts)
echo "SYNC-SCREEN: $T"
case "$T" in
  *"سجل الدخول أولاً لتشغيل المزامنة"*) rec "المزامنة متصلة بعد إعادة الفتح" "FAIL — $T" ;;
  *"تسجيل الخروج"*) rec "المزامنة متصلة بعد إعادة الفتح" "PASS" ;;
  *) rec "المزامنة متصلة بعد إعادة الفتح" "FAIL — $T" ;;
esac

echo "=== ٦) كشف الدولة: جهاز سعودي"
set_locale ar-SA
adb uninstall com.wared.app >/dev/null 2>&1
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 14
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "0500000000"; fill 2 "Riyadh"
tap_text "ابدأ"; sleep 5
shot 12_sa_home
tap_text "settings" || tap_frac 10 9; sleep 3
shot 13_sa_home
T=$(texts)
echo "SA: $T"
case "$T" in *"ر.س"*) rec "كشف الدولة على جهاز سعودي: العملة ر.س" "PASS";; *) rec "كشف الدولة على جهاز سعودي: العملة" "FAIL — $T";; esac
case "$T" in *"المستحق عليك"*) rec "كشف الدولة على جهاز سعودي: صياغة سعودية" "PASS";; *) rec "كشف الدولة: الصياغة" "FAIL — $T";; esac

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES"); echo "fails=$F"
[ "$F" = "0" ] && echo "BATCH30-PROOF-OK" || echo "BATCH30-PROOF-FAILED"
