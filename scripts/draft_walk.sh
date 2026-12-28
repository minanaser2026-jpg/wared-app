#!/usr/bin/env bash
# مسار «احفظ الفاتورة وكمّلها بعدين» بإيد adb على محاكي حقيقي.
# التطبيق لازم يكون مبني بـ--dart-define=WALK=true (semantics + بيانات مزروعة).
set +e
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/draft_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want):
        out(n); raise SystemExit(0)
for n in nodes:
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))):
        out(n); raise SystemExit(0)
raise SystemExit(1)
PY
}


# ضغطة بنسبة من الشاشة (للأزرار اللي ملهاش نص، زي زر + في الشريط السفلي).
tap_frac() {
  local size w h x y
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | grep -o '[0-9]*x[0-9]*' | tail -1)
  w=${size%x*}; h=${size#*x}
  x=$(python3 -c "print(int($w*$1))")
  y=$(python3 -c "print(int($h*$2))")
  echo "TAP-FRAC $1,$2 -> $x,$y (screen ${w}x${h})"
  adb shell input tap $x $y
  sleep 2
}

tap_text() {
  local label="$1" c
  for i in 1 2 3 4; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    echo "MISS «$label» (محاولة $i)"
    [ "$i" = "2" ] && { echo "SCROLL لتحت"; adb shell input swipe 540 1800 540 1100 300; sleep 1; }
    [ "$i" = "4" ] && echo "SCREEN-NOW: $(texts)"
    sleep 2
  done
  echo "FAIL «$label»"
  return 1
}

back() { adb shell input keyevent 4; sleep 2; }
wait_app() {
  for i in $(seq 1 25); do
    if adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus.*com.wared.app"; then
      echo "APP IN FOREGROUND"; return 0
    fi
    sleep 1
  done
  echo "APP NOT IN FOREGROUND:"; adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" | head -4
  return 1
}
check() { if echo "$1" | grep -q "$2"; then echo "CHECK-OK $2"; else echo "CHECK-MISS $2"; fi; }

echo "=== [draft] تثبيت نسخة المسار"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 8
shot 01_home
echo "HOME-TEXTS: $(texts)"

echo "=== [draft] فاتورة جديدة + صنف"
tap_text "receipt_long"
tap_frac 0.5 0.886
shot 02_new_invoice
echo "NEW-TEXTS: $(texts)"
tap_text "ابحث بالاسم أو الباركود"
sleep 2
shot 03_item_sheet
echo "SHEET-TEXTS: $(texts)"
tap_text "زيت عافية 1 لتر"
sleep 2
shot 04_with_item
T=$(texts); echo "WITH-ITEM-TEXTS: $T"; check "$T" "احفظها وكمّلها بعدين"

echo "=== [draft] الحفظ كمسودة"
tap_text "احفظها وكمّلها بعدين"
sleep 3
shot 05_after_save
T=$(texts); echo "AFTER-SAVE-TEXTS: $T"; check "$T" "مسودات محفوظة"

echo "=== [draft] الرجوع للمسودة"
tap_text "عميل نقدي"
sleep 2
shot 06_resumed
T=$(texts); echo "RESUMED-TEXTS: $T"; check "$T" "زيت عافية 1 لتر"

echo "=== [draft] إكمال الفاتورة"
tap_text "مراجعة الفاتورة"
sleep 2
shot 07_review
echo "REVIEW-TEXTS: $(texts)"
tap_text "حفظ الفاتورة"
sleep 5
shot 08_saved
echo "SAVED-TEXTS: $(texts)"
# شاشة «تم حفظ الفاتورة» — بنرجع منها للفواتير عشان نتأكد إن المسودة اتشالت
tap_text "العودة إلى الرئيسية"
sleep 3
tap_text "receipt_long"
sleep 3
shot 09_back_to_list
T=$(texts); echo "LIST-TEXTS: $T"
if echo "$T" | grep -q "مسودات محفوظة"; then echo "CHECK-FAIL المسودة لسه موجودة بعد الحفظ"; else echo "CHECK-OK المسودة اتشالت بعد ما الفاتورة اتسجلت"; fi
check "$T" "فاتورة 2"
echo "DRAFT-LOG:"
adb logcat -d | grep -a "DRAFT>" | tail -8
echo "--- مسودات في القاعدة:"
adb shell 'run-as com.wared.app ls -l databases 2>/dev/null' | tail -5

echo "=== LOG ==="
adb logcat -d | grep -a -E "FLUTTER-ERROR|ZONE-ERROR|DRAFT" | tail -15
ls -l screenshots/
