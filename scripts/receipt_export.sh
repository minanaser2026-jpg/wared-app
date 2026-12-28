#!/usr/bin/env bash
# إثبات إن ملف الإيصال بينزل في مجلد عام يشوفه المستخدم: Download/WARED ONE
# التطبيق لازم يكون مبني بـ--dart-define=WALK=true (semantics + بيانات مزروعة).
# كل خطوة بضغطة حقيقية على الشاشة، وبنقرا اللوج والمجلد من الجهاز نفسه.
set +e
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/exp_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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

tap_text() {
  local label="$1" c
  for i in 1 2 3 4; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    echo "MISS «$label» (محاولة $i)"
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

echo "=== [export] تثبيت نسخة المسار"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 8
shot 01_home
echo "HOME-TEXTS: $(texts)"

echo "=== [export] الفواتير → الفاتورة المزروعة → الإيصال"
tap_text "receipt_long"
shot 02_invoices
echo "INVOICES-TEXTS: $(texts)"
tap_text "محمود عبد الله"
shot 03_detail
echo "DETAIL-TEXTS: $(texts)"
tap_text "الإيصال"
sleep 2
shot 04_receipt
echo "RECEIPT-TEXTS: $(texts)"

echo "=== [export] «حفظ نسخة» — الملف المفروض ينزل في Download/WARED ONE"
tap_text "حفظ نسخة"
sleep 3
shot 05_saved
echo "AFTER-SAVE-TEXTS: $(texts)"

echo "=== [export] اللي على الجهاز فعلًا (قراءة مباشرة من الذاكرة العامة)"
echo "--- ls /sdcard/Download:"
adb shell 'ls -l /sdcard/Download/' 2>&1 | tail -20
echo "--- ls \"/sdcard/Download/WARED ONE/\":"
adb shell 'ls -l "/sdcard/Download/WARED ONE/"' 2>&1 | tail -20
echo "--- find pdf:"
adb shell 'find /sdcard/Download -type f -name "*.pdf"' 2>&1 | tail -10
echo "--- أول 5 بايت من الملف (لازم يبدأ %PDF-):"
adb shell 'head -c 5 "/sdcard/Download/WARED ONE/wared-receipt-1.pdf"' 2>&1 | tail -3
echo "--- MediaStore downloads:"
adb shell 'content query --uri content://media/external/downloads --projection _display_name:_size:relative_path' 2>&1 | tail -10

echo "--- سحب الملف من الجهاز كدليل"
adb pull "/sdcard/Download/WARED ONE/wared-receipt-1.pdf" screenshots/wared-receipt-1.pdf 2>&1 | tail -2
ls -l screenshots/

echo "=== [export] نسخة احتياطية من شاشة المزامنة"
back
tap_text "home"
tap_text "settings"
shot 06_settings
echo "SETTINGS-TEXTS: $(texts)"
tap_text "المزامنة السحابية"
shot 07_sync
echo "SYNC-TEXTS: $(texts)"
tap_text "تنزيل نسخة من بياناتي"
sleep 4
shot 08_backup
echo "AFTER-BACKUP-TEXTS: $(texts)"
echo "--- find backup:"
adb shell 'find /sdcard/Download -type f \( -name "*backup*" -o -name "*نسخة*" -o -name "*.wared*" \)' 2>&1 | tail -10
adb shell 'ls -l "/sdcard/Download/WARED ONE/"' 2>&1 | tail -20

echo "=== LOG (export-related) ==="
adb logcat -d | grep -a -E "EXPORT|wared/exports|saveToDownloads" | tail -20
ls -l screenshots/
