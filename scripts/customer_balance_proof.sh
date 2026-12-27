#!/usr/bin/env bash
# إثبات رصيد العميل على 1.0.9 (32):
#   عميل جديد من داخل شاشة الفاتورة → فاتورة ٥٠٠ آجلة → العميل في القائمة يوري ٥٠٠ و«مستحق»،
#   وبعد دفعة ٢٠٠ يوري ٣٠٠، وبعد سداد الباقي يوري «مسدد».
# الاستخدام: customer_balance_proof.sh <apk>
set +e
mkdir -p screenshots
N=0
RES=screenshots/results_customer.txt
: > "$RES"
shot() { N=$((N+1)); local f="screenshots/cb_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $1"; return 0; }; sleep 2; done; }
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
    local n
    n=$(grep -o 'text="[^"]' /tmp/ui.xml 2>/dev/null | wc -l)
    if [ "$n" -ge 4 ]; then
      return 0
    fi
    echo "DUMP-RETRY $_i: $OUT" >&2
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
    sleep 2
  done
  return 1
}
texts() { dump >/dev/null || { echo "NO-DUMP"; return 1; }; python3 - <<'PY'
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
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))):
        b=box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PY
}
tap_text() { local l="$1" c; for i in 1 2 3 4 5; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 2; done; echo "MISS «$l»"; return 1; }
has() { case "$1" in *"$2"*) return 0;; *) return 1;; esac; }
rec() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }
wait_text() { local l="$1" n="${2:-12}" i; for i in $(seq 1 "$n"); do has "$(texts)" "$l" && return 0; sleep 2; done; return 1; }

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
clear_type() { local c="$1" s="$2"; [ -z "$c" ] && return 1; [ "${c#NO-EDIT}" != "$c" ] && return 1; adb shell input tap $c; sleep 1; adb shell input keyevent KEYCODE_MOVE_END; sleep 1; for i in $(seq 1 14); do adb shell input keyevent KEYCODE_DEL >/dev/null 2>&1; done; sleep 1; adb shell input text "$s"; sleep 1; kbd_hide; }
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 1; }
go_home() { local i; for i in 1 2 3; do tap_text "الرئيسية" >/dev/null 2>&1 && { sleep 2; return 0; }; adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 4; done; return 1; }
gear() { local size w h; size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); w=${size%x*}; h=${size#*x}; adb shell input tap $((w/8)) $((h/12)); sleep 3; }
open_customers() {
  local i k T
  for i in 1 2 3; do
    tap_text "الإعدادات" >/dev/null 2>&1
    sleep 3
    T=$(texts)
    case "$T" in *"الإصدار"*) ;; *) gear; T=$(texts);; esac
    echo "SETTINGS($i): $(printf '%s' "$T" | cut -c1-100)"
    for k in 1 2 3 4 5; do
      if has "$T" "العملاء"; then
        tap_text "العملاء" >/dev/null 2>&1; sleep 3; return 0
      fi
      swipe_up
      T=$(texts)
    done
    adb shell input keyevent 4 >/dev/null 2>&1; sleep 2
  done
  return 1
}
row_text() { python3 - "$1" <<'PY4'
import sys, re, xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
want=sys.argv[1]
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit(1)
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
anchor=None
for n in t.iter('node'):
    if box(n) and norm(n.get('text'))==want:
        anchor=box(n); break
if anchor is None:
    print('NO-ROW'); raise SystemExit(0)
top=anchor[1]-90; bot=anchor[3]+90
out=[]
for n in t.iter('node'):
    b=box(n)
    if not b: continue
    s=norm(n.get('text'))
    if not s: continue
    if b[1]>=top and b[3]<=bot:
        out.append(s)
print(' | '.join(out))
PY4
}

APK="$1"

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 5

echo "=== تثبيت وضبط المحل"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
wait_text "ابدأ" 15 || wait_text "تخطي" 5
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"; sleep 6
shot 01_home

echo "=== صنف بـ٥٠٠"
tap_text "الأصناف"; sleep 2
tap_text "إضافة صنف"; sleep 3
fill 0 "Widget"; fill 1 "50000"; fill 2 "40000"; fill 3 "20"
tap_text "حفظ الصنف"; sleep 3
T=$(texts); echo "ITEMS: $T"
has "$T" "Widget" && rec "الصنف اتضاف" "PASS" || rec "الصنف اتضاف" "FAIL — $T"

echo "=== فاتورة ٥٠٠ لعميل جديد من داخل الفاتورة، آجلة"
go_home
tap_text "فاتورة جديدة"; sleep 3
tap_text "إضافة صنف"; sleep 3
tap_text "Widget"; sleep 2
tap_text "عميل نقدي"; sleep 3
shot 02_picker
tap_text "عميل جديد"; sleep 2
fill 0 "TestCust"; fill 1 "01000000002"
tap_text "حفظ العميل"; sleep 3
T=$(texts); echo "AFTER_NEW_CUST: $T"
has "$T" "TestCust" && rec "العميل الجديد اتربط بالفاتورة (اسمه ظاهر)" "PASS" || rec "العميل الجديد اتربط بالفاتورة (اسمه ظاهر)" "FAIL — $T"
tap_text "مراجعة الفاتورة"; sleep 2
wait_text "حفظ الفاتورة" 12 || true
# شيت طريقة الدفع: ننتظر «بطاقة» (علامة إن الشيت فتح) وبعدها نختار «آجل»
tap_text "طريقة الدفع"; wait_text "بطاقة" 10 || true
tap_text "آجل"; sleep 2
T=$(texts); echo "METHOD: $T"
case "$T" in
  *"آجل"*) rec "اتحددت طريقة الدفع آجل" "PASS" ;;
  *) rec "اتحددت طريقة الدفع آجل" "FAIL — $T" ;;
esac
wait_text "حفظ الفاتورة" 10 || true
shot 03_review
T=$(texts); echo "REVIEW: $T"
has "$T" "آجل" && rec "طريقة الدفع آجل" "PASS" || rec "طريقة الدفع آجل" "FAIL — $T"
tap_text "حفظ الفاتورة"; sleep 5
shot 04_saved

echo "=== قائمة العملاء بعد فاتورة غير مدفوعة"
go_home
if open_customers; then rec "شاشة العملاء فتحت" "PASS"; else rec "شاشة العملاء فتحت" "FAIL"; fi
wait_text "TestCust" 15 || true
sleep 3
shot 05_customers_due
T=$(texts); echo "CUSTOMERS: $T"
has "$T" "TestCust" && rec "العميل ظاهر في القائمة" "PASS" || rec "العميل ظاهر في القائمة" "FAIL — $T"
has "$T" "مستحق" && rec "حالة العميل «مستحق»" "PASS" || rec "حالة العميل «مستحق»" "FAIL — $T"
case "$T" in *"مسدد"*) rec "مفيش «مسدد» على عميل عليه فلوس" "FAIL — $T";; *) rec "مفيش «مسدد» على عميل عليه فلوس" "PASS";; esac
case "$T" in
  *"500"*|*"٥٠٠"*) rec "الرصيد الظاهر ٥٠٠" "PASS" ;;
  *) rec "الرصيد الظاهر ٥٠٠" "FAIL — $T" ;;
esac

echo "=== دفعة ٢٠٠: الباقي ٣٠٠"
tap_text "TestCust" >/dev/null 2>&1; sleep 3
T=$(texts); echo "DETAIL: $T"
has "$T" "كشف الحساب" && rec "شاشة العميل فتحت" "PASS" || rec "شاشة العميل فتحت" "FAIL — $T"
shot 06_customer_detail
tap_text "تسجيل دفعة" >/dev/null 2>&1; sleep 3
clear_type "$(tap_edit_last)" "200"
tap_text "حفظ" >/dev/null 2>&1
wait_text "300" 12 || wait_text "٣٠٠" 4 || true
sleep 2
T=$(texts); echo "AFTER_PAY: $T"
case "$T" in
  *"300"*|*"٣٠٠"*) rec "بعد دفعة ٢٠٠ الباقي ٣٠٠ (مش ١٠٠)" "PASS" ;;
  *) rec "بعد دفعة ٢٠٠ الباقي ٣٠٠ (مش ١٠٠)" "FAIL — $T" ;;
esac
adb shell input keyevent 4 >/dev/null 2>&1
wait_text "TestCust" 12 || true
sleep 3
shot 07_customers_partial
T=$(texts); echo "CUSTOMERS2: $T"
case "$T" in
  *"300"*|*"٣٠٠"*) rec "القائمة بتوري ٣٠٠ بعد الدفعة" "PASS" ;;
  *) rec "القائمة بتوري ٣٠٠ بعد الدفعة" "FAIL — $T" ;;
esac

echo "=== سداد الباقي ٣٠٠: «مسدد»"
tap_text "TestCust" >/dev/null 2>&1; sleep 3
tap_text "تسجيل دفعة" >/dev/null 2>&1; sleep 3
clear_type "$(tap_edit_last)" "300"
tap_text "حفظ" >/dev/null 2>&1; sleep 4
adb shell input keyevent 4 >/dev/null 2>&1
wait_text "TestCust" 12 || true
sleep 3
shot 08_customers_settled
T=$(texts); echo "CUSTOMERS3: $T"
case "$T" in *"مسدد"*) rec "بعد سداد الباقي بقى «مسدد»" "PASS";; *) rec "بعد سداد الباقي بقى «مسدد»" "FAIL — $T";; esac

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES"); U=$(grep -c '|UNPROVEN' "$RES")
echo "fails=$F unproven=$U"
[ "$F" = "0" ] && echo "CUSTOMER-BALANCE-PROOF-OK" || echo "CUSTOMER-BALANCE-PROOF-FAILED"
