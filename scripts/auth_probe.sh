#!/usr/bin/env bash
# فحص تسجيل الدخول والمزامنة على محاكي حقيقي، خطوة بخطوة، بصور ولوج.
# التطبيق لازم يكون مبني بـ--dart-define=WALK=true (نفس نسخة المسار).
set +e
# إخفاء نوافذ ANR/الانهيار: نافذة «Pixel Launcher isn't responding» كانت بتمنع
# كل اللمسات في الرن السابق (كل خطوة كانت بترجع FAIL وSCREEN-NOW = نفس النافذة).
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots
N=0
EMAIL="waredqa$(date +%s)@example.com"
PASS="Wared2026qa"

shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/auth_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }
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
    sleep 2
  done
  echo "FAIL «$label»"; echo "SCREEN-NOW: $(texts)"; return 1
}
# الضغط على أول عنصر قابل للضغط فيه النص ده — العنوان مش قابل للضغط،
# فده بيضمن إننا بندوس الزر مش العنوان اللي بنفس الاسم.
tap_button() {
  local label="$1" c
  for i in 1 2 3; do
    dump
    c=$(python3 - "$label" <<'PYBTN'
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
    b = box(n)
    if not b: continue
    txt = norm(n.get('text')) or norm(n.get('content-desc'))
    if want in txt and n.get('clickable') == 'true':
        print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PYBTN
)
    if [ -n "$c" ]; then echo "TAP-BTN «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    sleep 2
  done
  echo "FAIL-BTN «$label»"; return 1
}
# الضغط على خانة الكتابة رقم N (0 = الأولى) من غير الاعتماد على نص Hint
tap_edit() {
  local idx="${1:-0}" c
  dump
  c=$(python3 - "$idx" <<'PYEDT'
import sys, re, xml.etree.ElementTree as ET
idx = int(sys.argv[1])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
edits = []
for n in t.iter('node'):
    if 'EditText' in (n.get('class') or ''):
        b = box(n)
        if b: edits.append(b)
edits.sort(key=lambda b: (b[1], b[0]))
if idx < len(edits):
    b = edits[idx]
    print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PYEDT
)
  if [ -n "$c" ]; then echo "TAP-EDIT[$idx] $c"; adb shell input tap $c; sleep 1; return 0; fi
  echo "NO-EDIT[$idx]"; return 1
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
wait_app() {
  for i in $(seq 1 25); do
    if adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus.*com.wared.app"; then echo "APP IN FOREGROUND"; return 0; fi
    sleep 1
  done
  echo "APP NOT IN FOREGROUND"; return 1
}
allow_permission() {
  dump
  if grep -q "Allow" /tmp/ui.xml 2>/dev/null; then
    local c
    c=$(center_of "Allow")
    if [ -n "$c" ]; then echo "TAP allow $c"; adb shell input tap $c; sleep 2; return 0; fi
  fi
  return 0
}

# إحداثيات نسبية من مقاس الشاشة الحقيقي — الصور مصغّرة، فالأرقام الثابتة بتغلط.
SCREEN=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk '{print $3}')
SW=${SCREEN%x*}; SH=${SCREEN#*x}
[ -z "$SW" ] && SW=1080
[ -z "$SH" ] && SH=2340
echo "SCREEN: ${SW}x${SH}"
# نسب مقيسة من صور الشاشة (مركز كل عنصر ÷ ارتفاع الشاشة)
Y_EMAIL=$((SH*332/1000))
Y_PASS=$((SH*406/1000))
Y_BTN_SIGNIN=$((SH*504/1000))
Y_BTN_CREATE=$((SH*491/1000))
X_MID=$((SW/2))
echo "COORDS: mid=$X_MID email=$Y_EMAIL pass=$Y_PASS signin=$Y_BTN_SIGNIN create=$Y_BTN_CREATE"

open_sync() {
  wait_app
  tap_text "settings"
  tap_text "المزامنة السحابية"
}

echo "=== [auth] تفعيل الشريط الثلاثي وتثبيت النسخة"
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
sleep 10
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
open_sync
shot 01_sync_before
echo "SYNC-BEFORE: $(texts)"

echo "=== [auth] الجزء أ: دخول بحساب موجود بالفعل ثم حذفه"
EXIST_EMAIL="waredqa1798282250@example.com"
EXIST_PASS="Wared2026qa"
open_sync
shot 20a_signin_for_existing
echo "SIGNIN-EXISTING-SCREEN: $(texts)"
adb shell input tap $X_MID $Y_EMAIL
sleep 1
adb shell input text "$EXIST_EMAIL"
sleep 1
adb shell input tap $X_MID $Y_PASS
sleep 1
adb shell input text "$EXIST_PASS"
sleep 1
adb shell input keyevent 4
sleep 2
shot 20b_existing_filled
echo "EXISTING-FILLED: $(texts)"
# زر «تسجيل الدخول» في وضع الدخول عند y≈1179 على 1080×2340 (مقيس من صورة الشاشة)
adb shell input tap $X_MID $Y_BTN_SIGNIN
sleep 12
shot 20c_after_signin_existing
T=$(texts); echo "AFTER-SIGNIN-EXISTING: $T"
echo "$T" | grep -q "تسجيل الخروج" && echo "RESULT SIGNIN2=OK" || echo "RESULT SIGNIN2=FAIL"

echo "=== [auth] حذف الحساب الموجود"
tap_text "settings"
sleep 3
adb shell input swipe 540 1700 540 300 300
sleep 1
adb shell input swipe 540 1700 540 300 300
sleep 1
adb shell input swipe 540 1700 540 300 300
sleep 2
shot 21_settings_bottom
echo "SETTINGS-BOTTOM: $(texts)"
tap_text "حذف الحساب وكل البيانات"
sleep 4
shot 22_delete_dialog1
echo "DELETE-DIALOG1: $(texts)"
tap_button "متابعة"
sleep 3
shot 23_delete_dialog2
echo "DELETE-DIALOG2: $(texts)"
tap_button "حذف نهائي"
sleep 15
shot 24_delete_done
T=$(texts); echo "DELETE-DONE2: $T"
echo "$T" | grep -q "تسجيل الخروج" && echo "RESULT DELETE2=SIGNED-IN-STILL" || echo "RESULT DELETE2=SIGNED-OUT"

echo "=== [auth] إنشاء حساب بالإيميل: $EMAIL"
tap_button "إنشاء حساب جديد"
shot 02_create_mode
echo "CREATE-MODE: $(texts)"
adb shell input tap $X_MID $Y_EMAIL
sleep 1
adb shell input text "$EMAIL"
sleep 1
adb shell input tap $X_MID $Y_PASS
sleep 1
adb shell input text "$PASS"
sleep 1
adb shell input keyevent 4
sleep 2
shot 03_filled
echo "FILLED: $(texts)"
tap_button "إنشاء حساب"
sleep 10
shot 04_after_signup
T=$(texts); echo "AFTER-SIGNUP: $T"
echo "$T" | grep -q "تسجيل الخروج" && echo "RESULT SIGNUP=OK" || echo "RESULT SIGNUP=FAIL"

echo "=== [auth] تسجيل خروج ثم دخول بنفس الحساب"
tap_button "تسجيل الخروج"
sleep 5
shot 05_signed_out
echo "SIGNED-OUT: $(texts)"
adb shell input tap $X_MID $Y_EMAIL
sleep 1
adb shell input text "$EMAIL"
sleep 1
adb shell input tap $X_MID $Y_PASS
sleep 1
adb shell input text "$PASS"
sleep 1
adb shell input keyevent 4
sleep 2
shot 05b_filled_signin
echo "SIGNIN-FILLED: $(texts)"
adb shell input tap $X_MID $Y_BTN_SIGNIN
sleep 10
shot 06_after_signin
T=$(texts); echo "AFTER-SIGNIN: $T"
echo "$T" | grep -q "تسجيل الخروج" && echo "RESULT SIGNIN=OK" || echo "RESULT SIGNIN=FAIL"

echo "=== [auth] الجلسة بعد إغلاق التطبيق"
adb shell am force-stop com.wared.app
sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
open_sync
shot 07_session_after_restart
T=$(texts); echo "SESSION-AFTER-RESTART: $T"
echo "$T" | grep -q "تسجيل الخروج" && echo "RESULT SESSION=OK" || echo "RESULT SESSION=FAIL"

echo "=== [auth] زامن الآن"
tap_button "زامن الآن"
sleep 8
shot 08_after_sync
echo "AFTER-SYNC: $(texts)"

echo "=== [auth] حذف الحساب من الإعدادات"
tap_text "settings"
sleep 2
adb shell input swipe 540 1600 540 400 300
sleep 1
adb shell input swipe 540 1600 540 400 300
sleep 2
shot 10_settings_bottom
echo "SETTINGS-BOTTOM: $(texts)"
tap_text "حذف الحساب وكل البيانات"
sleep 3
shot 11_delete_dialog1
echo "DELETE-DIALOG1: $(texts)"
tap_button "متابعة"
sleep 2
shot 12_delete_dialog2
echo "DELETE-DIALOG2: $(texts)"
tap_button "حذف نهائي"
sleep 12
shot 13_delete_done
T=$(texts); echo "DELETE-DONE: $T"
echo "$T" | grep -q "تسجيل الخروج" && echo "RESULT DELETE=SIGNED-IN-STILL" || echo "RESULT DELETE=SIGNED-OUT"

echo "=== [auth] دخول بجوجل"
open_sync
tap_button "الدخول بحساب جوجل"
sleep 10
shot 09_google
echo "GOOGLE: $(texts)"
echo "صور الفحص: $(ls screenshots/auth_*.png 2>/dev/null | wc -l)"
echo "TEST-EMAIL: $EMAIL"
