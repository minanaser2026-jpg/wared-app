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

echo "=== [41] مقاس مينا: 720x1280 وشريط تنقل تلاتي"
adb shell wm size 720x1280 >/dev/null 2>&1
adb shell wm density 320 >/dev/null 2>&1
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
sleep 8
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app

echo "=== [42] رمز الإيصال: فاتورة قديمة رمزها القديم (TLV/Base64) متخزن في القاعدة"
adb shell wm size 720x1280 >/dev/null 2>&1
adb shell wm density 320 >/dev/null 2>&1
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
sleep 8
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 8
shot 01_home
echo "HOME-TEXTS: $(texts)"

tap_text "receipt_long"
sleep 2
shot 02_invoices
echo "INVOICES-TEXTS: $(texts)"

# الفاتورة القديمة مزروعة باسم «عميل قديم» ورمزها القديم متخزن زي ما هو.
tap_text "عميل قديم"
sleep 3
shot 03_legacy_detail
echo "DETAIL-TEXTS: $(texts)"

tap_text "الإيصال"
sleep 3
shot 04_legacy_receipt
echo "RECEIPT-TEXTS: $(texts)"
# آخر الشاشة: لازم سطر «امسح الرمز…» يبان كامل وفوق شريط النظام بمسافة.
adb shell input swipe 360 1000 360 300 300; sleep 2
adb shell input swipe 360 1000 360 300 300; sleep 2
shot 04b_receipt_bottom
echo "RECEIPT-BOTTOM-TEXTS: $(texts)"
adb shell input swipe 360 400 360 1000 300; sleep 1

echo "=== [42] سطور الرمز من التطبيق نفسه"
adb logcat -d | grep -a "RECEIPT-QR>" | tail -3
echo "=== [42] الرمز القديم المتخزن في القاعدة (لازم يفضل زي ما هو)"
adb shell "run-as com.wared.app sqlite3 /data/data/com.wared.app/databases/wared.db 'SELECT seq, substr(qr,1,40) FROM invoices ORDER BY id DESC LIMIT 4;'" 2>&1 | tail -6

echo "=== [42] «حفظ نسخة» — الـPDF بيتعمل من نفس شاشة الإيصال"
adb shell input swipe 360 1050 360 420 300; sleep 2
tap_text "حفظ نسخة"
sleep 4
shot 05_saved
echo "AFTER-SAVE-TEXTS: $(texts)"
adb shell 'ls -l "/sdcard/Download/WARED ONE/"' 2>&1 | tail -10
PDF=$(adb shell 'find /sdcard/Download -type f -name "*.pdf" | tail -1' | tr -d '\r')
echo "PDF-PATH: $PDF"
if [ -n "$PDF" ]; then adb pull "$PDF" screenshots/receipt.pdf 2>&1 | tail -2; fi
ls -l screenshots/

echo "=== [42] صفحة الفاتورة على المتصفح بدقة الجهاز نفسها (720x1280)"
PAGE=$(adb logcat -d | grep -a "RECEIPT-QR>" | tail -1 | sed 's/.*RECEIPT-QR> //' | tr -d '\r')
echo "PAGE-URL: ${PAGE:0:90}..."
if [ -n "$PAGE" ]; then
  # كروم أول تشغيل بيعرض شاشة ترحيب — بنتخطاها بالعلامات وبندوس «المتابعة بدون حساب».
  adb shell 'echo "chrome --disable-fre --no-default-browser-check --no-first-run --disable-features=SigninPromo" > /data/local/tmp/chrome-command-line' >/dev/null 2>&1
  adb shell am set-debug-app --persistent com.android.chrome >/dev/null 2>&1
  adb shell am start -a android.intent.action.VIEW -d "$PAGE" >/dev/null 2>&1
  sleep 6
  tap_text "Use without an account" || true
  sleep 3
  tap_text "No thanks" || true
  sleep 2
  tap_text "Continue" || true
  sleep 8
  shot 06_page
  echo "PAGE-TEXTS: $(texts)"
  # ننزل لحد الرمز في الصفحة عشان يبان كامل ونتأكد إنه مقروء
  adb shell input swipe 360 1000 360 300 300; sleep 2
  adb shell input swipe 360 1000 360 400 300; sleep 2
  shot 06b_page_qr
  echo "PAGE-QR-TEXTS: $(texts)"
  adb shell input keyevent 4
fi
ls -l screenshots/
