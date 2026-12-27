#!/usr/bin/env bash
# إثبات 1.0.10 (33) على محاكي حقيقي، مقاس مينا الصغير بشريط ثلاث أزرار:
#   أ) اختيار طريقة الدفع إجباري لفاتورة العميل (الحفظ مقفول لحد ما يختار)، و«آجل» بتخليها مستحقة.
#   ب) أرقام التفصيل في الرئيسية (محصّل / مستحق / متأخر) وواحد منها بيفتح قائمة الفواتير.
#   ج) صف العميل في القائمة بيقول السبب بدل صفر جاف.
# الاستخدام: v33_proof.sh <apk>
set +e
mkdir -p screenshots
N=0
RES=screenshots/results_v33.txt
: > "$RES"
shot() { N=$((N+1)); local f="screenshots/v33_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $(printf %02d "$N") $1"; return 0; }; sleep 2; done; }
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  local i
  for i in 1 2 3; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    [ "$(grep -o 'text="[^"]' /tmp/ui.xml 2>/dev/null | wc -l)" -ge 3 ] && return 0
    sleep 2
  done
  echo "NO-DUMP" >&2
  return 1
}
texts() { dump >/dev/null || { echo NO-DUMP; return 1; }; python3 - <<'PY'
import xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
v=[]
for n in t.iter('node'):
    s=((n.get('text') or '').strip() or (n.get('content-desc') or '').strip()).translate(BIDI).strip()
    if s: v.append(s)
print(' | '.join(v))
PY
}
center_of() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
want=sys.argv[1].strip()
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
for n in t.iter('node'):
    if box(n) and (norm(n.get('text'))==want or norm(n.get('content-desc'))==want):
        b=box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
for n in t.iter('node'):
    if box(n) and want in norm(n.get('text')):
        b=box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PY
}
tap_text() { local l="$1" c; for i in 1 2 3; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 2; done; echo "MISS «$l»"; return 1; }
has() { case "$1" in *"$2"*) return 0;; *) return 1;; esac; }
rec() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }
wait_text() { local l="$1" n="${2:-10}" i; for i in $(seq 1 "$n"); do has "$(texts)" "$l" && return 0; sleep 2; done; return 1; }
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
swipe_up() { adb shell input swipe 360 1100 360 400 250; sleep 1; }
go_home() { local i; for i in 1 2 3; do tap_text "الرئيسية" >/dev/null 2>&1 && { sleep 2; return 0; }; adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 4; done; return 1; }

APK="$1"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
# مقاس مينا: صغير + شريط ثلاث أزرار
adb shell wm size 720x1280 >/dev/null 2>&1
adb shell wm density 320 >/dev/null 2>&1
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 4

echo "=== تثبيت وضبط المحل"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"; sleep 6
shot 01_home

echo "=== صنف"
tap_text "الأصناف" >/dev/null 2>&1; sleep 2
tap_text "إضافة صنف" >/dev/null 2>&1; sleep 3
fill 0 "Rice"; fill 1 "50000"; fill 2 "40000"; fill 3 "20"
tap_text "حفظ الصنف" >/dev/null 2>&1; sleep 3
T=$(texts); echo "ITEMS: $(printf '%s' "$T" | cut -c1-120)"

echo "=== فاتورة لعميل جديد: اختيار الدفع إجباري"
go_home
tap_text "فاتورة جديدة" >/dev/null 2>&1; sleep 3
tap_text "إضافة صنف" >/dev/null 2>&1; sleep 3
tap_text "Rice" >/dev/null 2>&1; sleep 2
tap_text "عميل نقدي" >/dev/null 2>&1; sleep 3
tap_text "عميل جديد" >/dev/null 2>&1; sleep 2
fill 0 "TestCust"; fill 1 "01000000002"
tap_text "حفظ العميل" >/dev/null 2>&1; sleep 3
tap_text "مراجعة الفاتورة" >/dev/null 2>&1; sleep 3
shot 02_review_nothing_picked
T=$(texts); echo "REVIEW: $T"
has "$T" "اختر" && rec "شاشة المراجعة بتطلب اختيار طريقة الدفع" "PASS" || rec "شاشة المراجعة بتطلب اختيار طريقة الدفع" "FAIL — $T"
case "$T" in *"اختر طريقة الدفع أولًا"*) rec "زر الحفظ مقفول وبيقول اختر الأول" "PASS";; *) rec "زر الحفظ مقفول وبيقول اختر الأول" "FAIL — $T";; esac

tap_text "طريقة الدفع" >/dev/null 2>&1; sleep 2
shot 03_payment_sheet
T=$(texts); echo "SHEET: $T"
has "$T" "مدفوعة الآن" && rec "اختيار «مدفوعة الآن» موجود" "PASS" || rec "اختيار «مدفوعة الآن» موجود" "FAIL — $T"
has "$T" "آجل" && rec "اختيار «آجل» موجود" "PASS" || rec "اختيار «آجل» موجود" "FAIL — $T"
tap_text "آجل" >/dev/null 2>&1; sleep 2
shot 04_review_credit
T=$(texts); echo "REVIEW2: $T"
has "$T" "آجل" && rec "بعد الاختيار الصف بيقول آجل" "PASS" || rec "بعد الاختيار الصف بيقول آجل" "FAIL — $T"
tap_text "حفظ الفاتورة" >/dev/null 2>&1; sleep 4
shot 05_saved

echo "=== الرئيسية: أرقام التفصيل"
go_home; sleep 2
shot 06_home_breakdown
T=$(texts); echo "HOME: $T"
for lbl in "محصّل" "مستحق" "متأخر"; do
  has "$T" "$lbl" && rec "الرئيسية بتوري «$lbl»" "PASS" || rec "الرئيسية بتوري «$lbl»" "FAIL — $T"
done
tap_text "مستحق" >/dev/null 2>&1; sleep 3
shot 07_due_list
T=$(texts); echo "DUE: $T"
has "$T" "الفواتير" && rec "الضغط على «مستحق» بيفتح قائمة الفواتير" "PASS" || rec "الضغط على «مستحق» بيفتح قائمة الفواتير" "FAIL — $T"
go_home

echo "=== قائمة العملاء: سبب الحالة"
SIZE=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); W=${SIZE%x*}; H=${SIZE#*x}
for try in 1 2 3; do
  tap_text "الإعدادات" >/dev/null 2>&1; sleep 3
  T=$(texts)
  case "$T" in *"الإصدار"*) break;; esac
  adb shell input tap $((W/8)) $((H/12)); sleep 3
  T=$(texts); case "$T" in *"الإصدار"*) break;; esac
  adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 3
done
for k in 1 2 3 4; do
  tap_text "العملاء" >/dev/null 2>&1 && break
  swipe_up
done
sleep 3
shot 08_customers_reason
T=$(texts); echo "CUSTOMERS: $T"
has "$T" "TestCust" && rec "العميل ظاهر في القائمة" "PASS" || rec "العميل ظاهر في القائمة" "FAIL — $T"
case "$T" in
  *"آخر فاتورة"*|*"مفيش فواتير"*|*"لم تُحصّل"*) rec "صف العميل بيقول السبب" "PASS" ;;
  *) rec "صف العميل بيقول السبب" "FAIL — $T" ;;
esac

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES")
echo "fails=$F"
if [ "$F" = "0" ]; then echo "V33-OK"; else echo "V33-FAILED"; exit 1; fi
