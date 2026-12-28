#!/usr/bin/env bash
# إثبات «استرجاع نسخة احتياطية» على محاكي حقيقي:
#   ١) تركيب النسخة، وفتح التطبيق، وإتمام بيانات المحل.
#   ٢) نحط ملف نسخة على الجهاز (Download) فيه أصناف وفاتورة وعميل.
#   ٣) الإعدادات ← المزامنة السحابية ← «استرجاع نسخة احتياطية» ← اختيار الملف.
#   ٤) صورة لنافذة التأكيد، وبعدها «استرجاع» ← رسالة النجاح.
#   ٥) فتح «الأصناف» والتأكد إن أصناف النسخة ظهرت فعلاً.
# الاستخدام: restore_walk.sh <apk>
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/restore_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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

tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump
    c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    sleep 2
  done
  echo "FAIL «$label»"
  return 1
}

wait_text() {
  local want="$1" tries="${2:-15}" t
  for _i in $(seq 1 "$tries"); do
    t=$(texts)
    case "$t" in *"$want"*) echo "SEEN «$want»"; return 0 ;; esac
    sleep 2
  done
  echo "TIMEOUT «$want» — SCREEN: $(texts)"
  return 1
}

tap_edit() {
  dump
  python3 - "$1" <<'PY2'
import sys, re, xml.etree.ElementTree as ET
idx = int(sys.argv[1])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
edits = [box(n) for n in t.iter('node') if 'EditText' in (n.get('class') or '') and box(n)]
if idx >= len(edits): print('NO-EDIT'); raise SystemExit(1)
b = edits[idx]
print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}

fill() {
  local idx="$1" s="$2" c
  c=$(tap_edit "$idx")
  if [ -z "$c" ] || [ "${c#NO-EDIT}" != "$c" ]; then echo "NO-FIELD $idx"; return 1; fi
  adb shell input tap $c; sleep 1
  adb shell input text "$s"; sleep 1
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 1
}

tap_frac() {
  local fx="$1" fy="$2" size w h
  # آخر سطر في wm size هو المقاس الفعلي (Override) لو فيه تغيير للمقاس
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | tail -1 | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  local x=$(( ${w%.*} * fx / 100 )) y=$(( ${h%.*} * fy / 100 ))
  echo "TAP frac($fx,$fy) -> $x $y"
  adb shell input tap "$x" "$y"; sleep 2
}

# السحب بيتحسب من مقاس الشاشة الفعلي (مش أرقام ثابتة) عشان يشتغل على أي مقاس.
swipe_up() {
  local size w h x y1 y2
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | tail -1 | awk -F': ' '{print $2}')
  w=${size%x*}; h=${size#*x}
  if [ -z "$w" ] || [ -z "$h" ]; then adb shell input swipe 540 1600 540 700 250 >/dev/null 2>&1; sleep 2; return; fi
  x=$(( w / 2 )); y1=$(( h * 82 / 100 )); y2=$(( h * 40 / 100 ))
  adb shell input swipe "$x" "$y1" "$x" "$y2" 250 >/dev/null 2>&1; sleep 2
}

version_now() { adb shell dumpsys package com.wared.app 2>/dev/null | tr -d '\r' | grep -m1 versionName | awk -F= '{print $2}' | awk '{print $1}'; }

APK="$1"
BACKUP_LOCAL="${2:-/tmp/wared-backup-test.json}"
WANT_SIZE="${3:-}"      # مثال: 728x1578 — مقاس جهاز المستخدم
WANT_DPI="${4:-}"       # مثال: 320
MODE="${5:-gesture}"    # gesture | threebutton
BACKUP_NAME="wared-backup-test.json"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

echo "=== مقاس الشاشة ووضع الأزرار"
if [ -n "$WANT_SIZE" ]; then
  adb shell wm size "$WANT_SIZE" >/dev/null 2>&1
fi
if [ -n "$WANT_DPI" ]; then
  adb shell wm density "$WANT_DPI" >/dev/null 2>&1
fi
if [ "$MODE" = "threebutton" ]; then
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
else
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1
fi
sleep 3
echo "MODE=$MODE SIZE=$(adb shell wm size | tr -d '\r') DENSITY=$(adb shell wm density | tr -d '\r')"

echo "=== تثبيت النسخة"
ls -la "$APK" || { echo "APK MISSING"; exit 1; }
adb install -r -d "$APK" 2>&1 | tail -2
echo "VERSION: $(version_now)"

echo "=== ملف النسخة على الجهاز"
ls -la "$BACKUP_LOCAL" || { echo "BACKUP MISSING"; exit 1; }
adb shell mkdir -p /sdcard/Download >/dev/null 2>&1
adb push "$BACKUP_LOCAL" "/sdcard/Download/$BACKUP_NAME" 2>&1 | tail -1
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE \
  -d "file:///sdcard/Download/$BACKUP_NAME" >/dev/null 2>&1
sleep 2
adb shell ls -la "/sdcard/Download/$BACKUP_NAME"

echo "=== أول فتح وبيانات المحل"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
shot store_filled
tap_text "ابدأ"
sleep 6
shot home

echo "=== الإعدادات ← المزامنة السحابية"
# زرار الإعدادات في أول الهيدر (شمال في العربية): ضغطة بالنسبة أوثق من
# الاسم لأن جملة «أضف بيانات محلك من الإعدادات» فيها نفس الكلمة.
tap_frac 10 9
sleep 3
tap_text "المزامنة السحابية" || { swipe_up; tap_text "المزامنة السحابية"; }
sleep 3
shot sync_screen
echo "SYNC-SCREEN: $(texts)"

echo "=== استرجاع نسخة احتياطية"
swipe_up
tap_text "استرجاع نسخة احتياطية" || { swipe_up; tap_text "استرجاع نسخة احتياطية"; }
sleep 4
shot picker
echo "PICKER: $(texts)"

# ملفات الجهاز: نفتح «التنزيلات» ونختار الملف بالاسم
tap_text "Show roots"
sleep 2
tap_text "Downloads"
sleep 3
shot picker_downloads
echo "PICKER-DOWNLOADS: $(texts)"
if ! tap_text "$BACKUP_NAME"; then
  tap_text "wared-backup-test"
fi
sleep 4
shot after_pick
echo "AFTER-PICK: $(texts)"

wait_text "استرجاع نسخة من بياناتك" 20
shot confirm
echo "CONFIRM: $(texts)"
tap_text "استرجاع"
OK=0
for _i in $(seq 1 30); do
  t=$(texts)
  case "$t" in
    *"تم استرجاع بياناتك"*) OK=1; echo "RESTORED"; break ;;
    *"تعذّر استرجاع"*) echo "RESTORE-FAILED: $t"; break ;;
  esac
  sleep 2
done
shot restored
echo "RESTORE-SCREEN: $(texts)"
if [ "$OK" != "1" ]; then echo "RESTORE-PROOF-FAILED (message)"; exit 1; fi

echo "=== الأصناف: أصناف النسخة ظهرت؟"
adb shell input keyevent 4 >/dev/null 2>&1; sleep 2
adb shell input keyevent 4 >/dev/null 2>&1; sleep 3
shot after_back
echo "AFTER-BACK: $(texts)"
tap_text "الأصناف"
sleep 3
shot items
ITEMS="$(texts)"
echo "ITEMS-SCREEN: $ITEMS"
case "$ITEMS" in
  *"أرز"*) echo "ITEM-RESTORED أرز" ;;
  *) echo "ITEM-MISSING أرز" ;;
esac
case "$ITEMS" in
  *"زيت"*) echo "ITEM-RESTORED زيت" ;;
  *) echo "ITEM-MISSING زيت" ;;
esac

echo "=== بعد قفل التطبيق وفتحه تاني: البيانات باقية؟"
adb shell am force-stop com.wared.app >/dev/null 2>&1; sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 12
tap_text "الأصناف"
sleep 3
shot items_relaunch
ITEMS2="$(texts)"
echo "ITEMS-RELAUNCH: $ITEMS2"
R1=0; R2=0
case "$ITEMS" in *"أرز"*) R1=1 ;; esac
case "$ITEMS2" in *"أرز"*) R2=1 ;; esac

if [ "$OK" = "1" ] && [ "$R1" = "1" ] && [ "$R2" = "1" ]; then
  echo "RESTORE-PROOF-OK"
else
  echo "RESTORE-PROOF-FAILED (message=$OK now=$R1 after_relaunch=$R2)"
  exit 1
fi
