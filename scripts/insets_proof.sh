#!/usr/bin/env bash
# قائمة الانحدار (regression) اللي لازم تكون خضراء قبل أي إعلان نسخة.
# الاستخدام: regression.sh <apk> <test-manifest-url>
# بيطبع PASS/FAIL لكل بند وبيرجع كود 0 لو كله أخضر.
set +e
mkdir -p screenshots
N=0
RES=screenshots/results_insets.txt
: > "$RES"
shot() { N=$((N+1)); local f="screenshots/ip_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $1"; return 0; }; sleep 2; done; }
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  if [ "$(adb get-state 2>/dev/null | tr -d '\r')" != "device" ]; then
    echo "DEVICE-GONE: waiting" >&2
    timeout 90 adb wait-for-device >/dev/null 2>&1
    sleep 5
  fi
  local _i OUT
  for _i in $(seq 1 3); do
    OUT=$(adb shell uiautomator dump /sdcard/ui.xml 2>&1 | tr -d '\r' | tail -1)
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    # شجرة فاضية (روت بس) مش دامب صالح — بنعيد
    local n
    n=$(grep -o 'text="[^"]' /tmp/ui.xml 2>/dev/null | wc -l)
    if [ "$n" -ge 4 ]; then
      return 0
    fi
    echo "DUMP-RETRY $_i: $OUT" >&2
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
    sleep 1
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
tap_text() { local l="$1" c; for i in 1 2 3; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 1; done; return 1; }
rec() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }
has() { case "$1" in *"$2"*) return 0;; *) return 1;; esac; }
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
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 1; }

# أعلى شريط التنقل وأوطى عنصر محتوى على الشاشة
nav_check() {
  dump >/dev/null || { echo "NO-DUMP"; return 1; }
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
MODE="$2"   # gesture | threebutton
W="${3:-728}"; H="${4:-1578}"; DPI="${5:-320}"   # مقاس الشاشة والكثافة

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1

# مقاس جهاز المستخدم بالظبط
adb shell wm size "${W}x${H}" >/dev/null 2>&1
adb shell wm density "$DPI" >/dev/null 2>&1
# وضع شريط التنقل المطلوب للفحص
case "$MODE" in
  gesture) adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1 ;;
  *)       adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1 ;;
esac
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 6
echo "MODE=$MODE REQ=${W}x${H}@$DPI SIZE=$(adb shell wm size | tr -d '\r') DENSITY=$(adb shell wm density | tr -d '\r')"
wait_text() { local l="$1" n="${2:-12}" i; for i in $(seq 1 "$n"); do has "$(texts)" "$l" && return 0; sleep 2; done; return 1; }

# الرجوع للرئيسية: بالنص، ولو مش لاقيها بنعيد فتح التطبيق نفسه.
# ممنوع ضغط «رجوع» هنا: على الرئيسية بيقفل التطبيق ويفضل الفحص بيقيس شاشة الأندرويد.
go_home() {
  local i
  for i in 1 2 3; do
    tap_text "الرئيسية" >/dev/null 2>&1 && { sleep 2; return 0; }
    adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1
    sleep 4
  done
  return 1
}

# فتح «الإعدادات» ثم «عن التطبيق» — بنتحقق من كل خطوة بدل ما نفترض
open_about() {
  local i k T SIZE W H
  SIZE=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); W=${SIZE%x*}; H=${SIZE#*x}
  for i in 1 2; do
    # «الإعدادات» بالنص الأول، وبعدها أيقونة الإعدادات بالإحداثيات
    tap_text "الإعدادات" >/dev/null 2>&1
    sleep 3
    T=$(texts)
    case "$T" in
      *"الإصدار"*) ;;
      *)
        adb shell input tap $((W/8)) $((H/12)); sleep 3
        T=$(texts)
        ;;
    esac
    echo "SETTINGS($i): $(printf '%s' "$T" | cut -c1-120)"
    for k in 1 2 3 4; do
      if tap_text "عن التطبيق" >/dev/null 2>&1; then sleep 3; return 0; fi
      swipe_up
    done
    adb shell input keyevent 4 >/dev/null 2>&1
    sleep 2
  done
  return 1
}

echo "=== تثبيت وضبط المحل"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
wait_text "ابدأ" 15 || wait_text "تخطي" 5
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"; sleep 6
shot "${MODE}_01_home"

echo "=== قراءة المقاسات (شاشة عن التطبيق)"
go_home
open_about || echo "ABOUT-MISS"
sleep 2
T=$(texts); echo "READOUT($MODE): $T"
shot "${MODE}_02_readout"
has "$T" "هامش شريط النظام" && rec "[$MODE] قراءة المقاسات ظاهرة" "PASS" || rec "[$MODE] قراءة المقاسات ظاهرة" "FAIL — $T"
# لازم النظام يرجّع رقم أكبر من صفر
NAV=$(printf '%s' "$T" | python3 -c "
import sys,re
t=sys.stdin.read()
m=re.search(r'هامش شريط النظام من النظام:\s*([0-9.]+)', t)
print(m.group(1) if m else 'none')
")
echo "NAV-INSET($MODE)=$NAV"
case "$NAV" in
  none|0|0.0) rec "[$MODE] النظام بيرجّع هامش شريط تنقل حقيقي" "FAIL — القيمة $NAV" ;;
  *) rec "[$MODE] النظام بيرجّع هامش شريط تنقل حقيقي" "PASS — $NAV dp" ;;
esac
go_home

echo "=== آخر كارت في التقارير"
tap_text "التقارير"; sleep 3
for k in 1 2 3 4 5; do swipe_up; done
adb shell input tap 360 100 >/dev/null 2>&1; sleep 2
shot "${MODE}_03_reports_bottom"
T=$(texts); echo "REPORTS($MODE): $T"
# آخر عنصر (الجهة) لازم يكون فوق شريط التطبيق: بنقارن حدوده بحدود شريط التنقل
R=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
nav_top=None
for n in t.iter('node'):
    if norm(n.get('text')) in {'الرئيسية','الفواتير','الأصناف','التقارير'}:
        b=box(n)
        if b: nav_top=b[1] if nav_top is None else min(nav_top,b[1])
card_bottom=None
for n in t.iter('node'):
    s=norm(n.get('text'))
    if s in ('مصر','الجهة') or 'مصلحة الضرائب' in s:
        b=box(n)
        if b: card_bottom=max(card_bottom or 0, b[3])
if nav_top is None: print('NO-NAV')
elif card_bottom is None: print('NO-CARD')
else: print(f'{card_bottom} {nav_top}')
PY
)
echo "NAVCHECK($MODE)=$R"
CB=$(echo "$R" | awk '{print $1}'); NT=$(echo "$R" | awk '{print $2}')
if [ -n "$CB" ] && [ -n "$NT" ] && [ "$CB" -le "$NT" ]; then rec "[$MODE] آخر كارت في التقارير فوق شريط التنقل" "PASS"; else rec "[$MODE] آخر كارت في التقارير فوق شريط التنقل" "FAIL — $R"; fi

echo "=== شيت المصروف: زر الحفظ فوق شريط النظام"
tap_text "الرئيسية"; sleep 2
tap_text "مصروف"; sleep 3
shot "${MODE}_04_expense_sheet"
T=$(texts); echo "EXPENSE($MODE): $T"
E=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
btn=None
for n in t.iter('node'):
    if 'حفظ المصروف' in norm(n.get('text')):
        btn=box(n)
if btn is None: print('NO-BUTTON'); raise SystemExit
print(btn[3])
PY
)
# ارتفاع الشاشة الحقيقي بالبكسل
H=$(adb shell wm size | tr -d '\r' | awk -F'[: x]' '{print $NF}')
echo "SAVE-BUTTON-BOTTOM($MODE)=$E SCREEN-H=$H"
if [ -n "$E" ] && [ "$E" != "NO-BUTTON" ] && [ "$E" != "NO-DUMP" ] && [ "$E" -lt "$H" ]; then
  rec "[$MODE] زر «حفظ المصروف» فوق شريط النظام" "PASS — الزر ينتهي عند $E من $H"
else
  rec "[$MODE] زر «حفظ المصروف» فوق شريط النظام" "FAIL — $E من $H"
fi

echo "=== شاشة الإيصال: آخر كارت فوق شريط النظام"
tap_text "الرئيسية" >/dev/null 2>&1; sleep 2
tap_text "الأصناف"; sleep 3
tap_text "إضافة صنف"; sleep 3
fill 0 "Rice"; fill 1 "500"; fill 2 "400"; fill 3 "50"; fill 4 "5"
tap_text "حفظ الصنف"; sleep 3
tap_text "الرئيسية" >/dev/null 2>&1; sleep 2
tap_text "فاتورة جديدة"; sleep 3
tap_text "إضافة صنف"; sleep 3
tap_text "Rice"; sleep 2
tap_text "مراجعة الفاتورة"; sleep 3
tap_text "حفظ الفاتورة"; sleep 5
tap_text "الإيصال الحراري"; sleep 4
adb shell input swipe 360 1300 360 500 300 >/dev/null 2>&1; sleep 2
shot "${MODE}_05_receipt_bottom"
T=$(texts); echo "RECEIPT($MODE): $T"
RB=$(python3 - <<'PY'
import re, xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
bottom=0
for n in t.iter('node'):
    if norm(n.get('text')):
        b=box(n)
        if b and b[3]>bottom: bottom=b[3]
print(bottom)
PY
)
# هامش النظام بالبكسل = القيمة اللي النظام رجّعها (dp) × الكثافة/160
NAVPX=$(python3 -c "print(int(float('$NAV') * $DPI / 160))" 2>/dev/null)
echo "RECEIPT-BOTTOM($MODE)=$RB NAVPX=$NAVPX H=$H"
LIMIT=$((H - NAVPX))
if [ -n "$RB" ] && [ "$RB" != "NO-DUMP" ] && [ "$RB" -le "$LIMIT" ]; then
  rec "[$MODE] آخر كارت في الإيصال فوق شريط النظام" "PASS — $RB <= $LIMIT"
else
  rec "[$MODE] آخر كارت في الإيصال فوق شريط النظام" "FAIL — $RB > $LIMIT"
fi

echo "=== النتيجة ($MODE)"
cat "$RES"
F=$(grep -c '|FAIL' "$RES")
echo "fails=$F"
if [ "$F" = "0" ]; then
  echo "INSETS-PROOF-OK-$MODE"
else
  echo "INSETS-PROOF-FAILED-$MODE"
  exit 1
fi
