#!/usr/bin/env bash
# مصفوفة حدود الشاشة على محاكي واحد: ٣ مقاسات × وضعين للتنقل، كلها في تشغيل واحد.
# لكل مقاس: نضبط المقاس والكثافة ووضع شريط التنقل، نعيد فتح التطبيق، وبعدين:
#   ١) هامش شريط النظام من النظام نفسه أكبر من صفر
#   ٢) آخر كارت في التقارير فوق شريط التنقل
#   ٣) زر «حفظ المصروف» فوق شريط النظام
#   ٤) آخر كارت في الإيصال فوق شريط النظام
# الاستخدام: insets_matrix.sh <apk>
set +e
mkdir -p screenshots
RES=screenshots/results_matrix.txt
: > "$RES"
APK="$1"
N=0

shot() { N=$((N+1)); local f="screenshots/mx_$(printf %02d "$N")_$1.png"; for i in 1 2; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && return 0; sleep 1; done; }

dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  local i
  for i in 1 2; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    [ "$(grep -o 'text="[^"]' /tmp/ui.xml 2>/dev/null | wc -l)" -ge 3 ] && return 0
    sleep 1
  done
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
raise SystemExit(1)
PY
}
tap_text() { local l="$1" c; for i in 1 2; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 1; done; return 1; }
rec() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }
swipe_up() { adb shell input swipe $((SW/2)) $((SH*3/4)) $((SW/2)) $((SH/4)) 250; sleep 1; }
go_home() { local i; for i in 1 2; do tap_text "الرئيسية" >/dev/null 2>&1 && { sleep 1; return 0; }; adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 3; done; return 1; }
fill_i() { local i="$1" s="$2" c; dump >/dev/null; c=$(python3 - "$i" <<'PY'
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
PY
); [ -z "$c" ] && return 1; [ "${c#NO-EDIT}" != "$c" ] && return 1; adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1; adb shell input keyevent 4 >/dev/null 2>&1; sleep 1; }

# هامش شريط النظام من النظام نفسه (بالبكسل)
inset_px() { adb shell dumpsys window displays 2>/dev/null | tr -d '\r' | grep -o 'stableInsets=.*' | head -1 | grep -o 'bottom=[0-9]*' | head -1 | cut -d= -f2; }

# حدود عنصر معيّن من آخر dump
bounds_of() { python3 - "$1" <<'PY'
import sys, re, xml.etree.ElementTree as ET
want=sys.argv[1].strip()
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
for n in t.iter('node'):
    if box(n) and want in norm(n.get('text')):
        b=box(n); print(f'{b[1]} {b[3]}'); raise SystemExit(0)
print('NO-ELEM')
PY
}
# أعلى شريط التنقل (نص التابات) من آخر dump
nav_top() { python3 - <<'PY'
import re, xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
def norm(s): return (s or '').translate(BIDI).strip()
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
def box(n):
    m=re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int,m)) if len(m)==4 else None
top=None
for n in t.iter('node'):
    if norm(n.get('text')) in {'الرئيسية','الفواتير','الأصناف','التقارير'}:
        b=box(n)
        if b: top=b[1] if top is None else min(top,b[1])
print(top if top is not None else 'NO-NAV')
PY
}

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1

echo "=== تثبيت وضبط المحل (مرة واحدة)"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill_i 0 "Nour"; fill_i 1 "01000000000"; fill_i 2 "Minya"
tap_text "ابدأ"; sleep 5

# صنف + فاتورة مرة واحدة عشان فحص الإيصال
tap_text "الأصناف" >/dev/null 2>&1; sleep 2
tap_text "إضافة صنف" >/dev/null 2>&1; sleep 2
fill_i 0 "Rice"; fill_i 1 "10000"; fill_i 2 "7000"; fill_i 3 "20"
tap_text "حفظ الصنف" >/dev/null 2>&1; sleep 2
go_home
tap_text "فاتورة جديدة" >/dev/null 2>&1; sleep 2
tap_text "إضافة صنف" >/dev/null 2>&1; sleep 2
tap_text "Rice" >/dev/null 2>&1; sleep 1
tap_text "مراجعة الفاتورة" >/dev/null 2>&1; sleep 2
tap_text "حفظ الفاتورة" >/dev/null 2>&1; sleep 4
tap_text "رجوع للرئيسية" >/dev/null 2>&1; sleep 2
go_home
T=$(texts); echo "AFTER-SETUP: $(printf '%s' "$T" | cut -c1-100)"

for CELL in "720 1280 320 gesture" "720 1280 320 threebutton" "728 1578 320 gesture" "728 1578 320 threebutton" "1080 2400 420 gesture" "1080 2400 420 threebutton"; do
  set -- $CELL
  W=$1; H=$2; DPI=$3; MODE=$4
  SW=$W; SH=$H
  echo "=== $W x $H @ $DPI · $MODE"
  adb shell wm size "${W}x${H}" >/dev/null 2>&1
  adb shell wm density "$DPI" >/dev/null 2>&1
  if [ "$MODE" = "gesture" ]; then
    adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1
  else
    adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
  fi
  adb shell am force-stop com.android.systemui >/dev/null 2>&1
  sleep 3
  adb shell am force-stop com.wared.app >/dev/null 2>&1
  sleep 1
  adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
  sleep 6

  INS=$(inset_px)
  echo "INSET[$W x $H $MODE]=$INS"
  case "$INS" in ''|0|none) rec "[$W x $H $MODE] هامش شريط النظام من النظام" "FAIL — $INS";; *) rec "[$W x $H $MODE] هامش شريط النظام من النظام" "PASS — $INS";; esac

  # ٢) التقارير
  tap_text "التقارير" >/dev/null 2>&1; sleep 2
  swipe_up; swipe_up
  shot "${W}x${H}_${MODE}_reports"
  dump >/dev/null
  CB=$(bounds_of "مصلحة الضرائب" | awk '{print $2}')
  NT=$(nav_top)
  echo "REPORTS[$MODE]=card=$CB nav=$NT"
  if [ -n "$CB" ] && [ -n "$NT" ] && [ "$CB" != "NO-ELEM" ] && [ "$NT" != "NO-NAV" ] && [ "$CB" -le "$NT" ]; then
    rec "[$W x $H $MODE] آخر كارت في التقارير فوق شريط التنقل" "PASS — $CB <= $NT"
  else
    rec "[$W x $H $MODE] آخر كارت في التقارير فوق شريط التنقل" "FAIL — card=$CB nav=$NT"
  fi

  # ٣) شيت المصروف
  go_home
  tap_text "مصروف" >/dev/null 2>&1; sleep 2
  shot "${W}x${H}_${MODE}_expense"
  dump >/dev/null
  BB=$(bounds_of "حفظ المصروف" | awk '{print $2}')
  INS2=$(inset_px); [ -z "$INS2" ] && INS2=0
  LIMIT=$((H - INS2))
  echo "EXPENSE[$MODE]=button=$BB limit=$LIMIT"
  if [ -n "$BB" ] && [ "$BB" != "NO-ELEM" ] && [ "$BB" -le "$LIMIT" ]; then
    rec "[$W x $H $MODE] زر حفظ المصروف فوق شريط النظام" "PASS — $BB <= $LIMIT"
  else
    rec "[$W x $H $MODE] زر حفظ المصروف فوق شريط النظام" "FAIL — button=$BB limit=$LIMIT"
  fi
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 1

  # ٤) الإيصال
  go_home
  tap_text "الفواتير" >/dev/null 2>&1; sleep 2
  tap_text "1" >/dev/null 2>&1; sleep 2
  tap_text "الإيصال الحراري" >/dev/null 2>&1; sleep 3
  for k in 1 2 3; do swipe_up; done
  shot "${W}x${H}_${MODE}_receipt"
  dump >/dev/null
  RB=$(bounds_of "الإجمالي" | awk '{print $2}')
  echo "RECEIPT[$MODE]=total=$RB limit=$LIMIT"
  if [ -n "$RB" ] && [ "$RB" != "NO-ELEM" ] && [ "$RB" -le "$LIMIT" ]; then
    rec "[$W x $H $MODE] آخر كارت في الإيصال فوق شريط النظام" "PASS — $RB <= $LIMIT"
  else
    rec "[$W x $H $MODE] آخر كارت في الإيصال فوق شريط النظام" "FAIL — total=$RB limit=$LIMIT"
  fi
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 1
done

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES")
echo "fails=$F"
if [ "$F" = "0" ]; then echo "MATRIX-OK"; else echo "MATRIX-FAILED"; exit 1; fi
