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
PASS="Wared!2026qa"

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
# لو ظهرت نافذة إذن النظام (إشعارات/كاميرا) بنضغط السماح
allow_permission() {
  dump
  if grep -q "Allow" /tmp/ui.xml 2>/dev/null; then
    local c
    c=$(center_of "Allow")
    if [ -n "$c" ]; then echo "TAP allow $c"; adb shell input tap $c; sleep 2; return 0; fi
  fi
  return 0
}

open_sync() {
  wait_app
  tap_text "settings"
  tap_text "المزامنة السحابية"
}

echo "=== [features] تثبيت وتشغيل"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 8
allow_permission

echo "=== [features] الفاتورة → الإيصال"
tap_text "receipt_long"
tap_text "محمود عبد الله"
tap_text "الإيصال"
sleep 3
shot 01_receipt_screen
T=$(texts); echo "RECEIPT-TEXTS: $T"
echo "$T" | grep -q "PDF" && echo "CHECK-OK receipt has PDF buttons" || echo "CHECK-MISS receipt PDF buttons"

echo "=== [features] حفظ PDF"
tap_text "حفظ PDF"
sleep 7
shot 02_pdf_saved
T=$(texts); echo "SAVE-TEXTS: $T"
echo "$T" | grep -q "اتحفظ" && echo "CHECK-OK pdf saved" || echo "CHECK-MISS pdf saved"

echo "=== [features] سحب ملف الـPDF من الجهاز"
adb shell run-as com.wared.app ls app_flutter 2>&1 | head -5
PDF=$(adb shell run-as com.wared.app ls app_flutter 2>/dev/null | tr -d "\r" | grep -m1 "pdf$")
echo "PDF-FILE: $PDF"
if [ -n "$PDF" ]; then
  adb exec-out run-as com.wared.app cat "app_flutter/$PDF" > "screenshots/receipt_export.pdf" 2>/dev/null
  echo "PDF-BYTES: $(stat -c%s screenshots/receipt_export.pdf 2>/dev/null)"
  head -c 5 screenshots/receipt_export.pdf
  echo ""
fi

echo "=== [features] مشاركة PDF"
tap_text "مشاركة PDF"
sleep 7
shot 03_share_sheet
echo "SHARE-TEXTS: $(texts)"
adb shell input keyevent 4
sleep 2

echo "=== [features] استعادة كلمة السر"
back
tap_text "settings"
tap_text "المزامنة السحابية"
sleep 2
shot 04_sync_screen
tap_text "الإيميل"
adb shell input text "wared.reset.qa@example.com"
adb shell input keyevent 111
tap_text "نسيت كلمة السر"
sleep 7
shot 05_reset_notice
T=$(texts); echo "RESET-TEXTS: $T"
echo "$T" | grep -q "إعادة تعيين" && echo "CHECK-OK reset sent" || echo "CHECK-MISS reset sent"

echo "=== [features] تأكيد الإيميل"
tap_text "معنديش حساب"
sleep 2
tap_text "الإيميل"
adb shell input text "waredverify$(date +%s)@example.com"
tap_text "كلمة السر"
adb shell input text "Wared!2026qa"
adb shell input keyevent 111
tap_text "إنشاء حساب"
sleep 9
shot 06_after_signup_verify
T=$(texts); echo "SIGNUP-TEXTS: $T"
echo "$T" | grep -q "مش متأكد" && echo "CHECK-OK verify banner" || echo "CHECK-MISS verify banner"
tap_text "أرسل الرسالة تاني"
sleep 6
shot 07_verify_resent
echo "VERIFY-TEXTS: $(texts)"
echo "صور: $(ls screenshots/*.png 2>/dev/null | wc -l)"
