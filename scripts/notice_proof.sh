#!/usr/bin/env bash
# إثبات إشعار التحديث على المحاكي من نسخة منشورة لنسخة منشورة:
#   ١) تثبيت النسخة القديمة (1.0.3 (26)) وفتحها → الإشعار لازم يظهر لوحده.
#   ٢) «لاحقًا» → الإشعار يقفل، وبعد إعادة الفتح مش يظهر تاني لنفس الإصدار.
#   ٣) الفحص اليدوي من الإعدادات → «تنزيل وتثبيت» → أندرويد يثبّت النسخة الجديدة.
#   ٤) بعد التثبيت: الإصدار الجديد، ومفيش إشعار تاني.
#   الاستخدام: notice_proof.sh <old.apk> <target version>
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/notice_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  local x=$(( ${w%.*} * fx / 100 )) y=$(( ${h%.*} * fy / 100 ))
  echo "TAP frac($fx,$fy) -> $x $y"
  adb shell input tap "$x" "$y"; sleep 2
}

version_now() { adb shell dumpsys package com.wared.app 2>/dev/null | tr -d '\r' | grep -m1 versionName | awk -F= '{print $2}' | awk '{print $1}'; }

APK_OLD="$1"
TARGET="${2:-1.0.4}"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

echo "=== تثبيت النسخة القديمة"
ls -la "$APK_OLD" || { echo "OLD APK MISSING"; exit 1; }
adb install -r -d "$APK_OLD" 2>&1 | tail -2
echo "BEFORE: $(version_now)"
adb shell appops set com.wared.app REQUEST_INSTALL_PACKAGES allow >/dev/null 2>&1
adb shell appops set com.wared.app INSTALL_PACKAGES allow >/dev/null 2>&1
adb push assets/test/logo_source.png /sdcard/Pictures/logo_source.png >/dev/null 2>&1
adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Pictures/logo_source.png >/dev/null 2>&1

echo "=== أول فتح: التعريف وبيانات المحل"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
echo "SCREEN0: $(texts)"
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
shot store_filled
tap_text "ابدأ"
sleep 5
shot after_store

echo "=== الإشعار بعد إعادة الفتح (لازم يظهر لوحده)"
adb shell am force-stop com.wared.app
sleep 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
NOTICE=0
for _i in $(seq 1 15); do
  t=$(texts)
  case "$t" in *"تحديث جديد متوفر"*) NOTICE=1; echo "NOTICE-SHOWN"; break ;; esac
  sleep 2
done
shot notice_open
echo "NOTICE-SCREEN: $(texts)"
if [ "$NOTICE" != "1" ]; then echo "NOTICE-DID-NOT-APPEAR"; exit 1; fi

echo "=== «لاحقًا»"
tap_text "لاحقًا"
sleep 3
shot after_later
echo "AFTER-LATER: $(texts)"

echo "=== إعادة فتح: الإشعار مش المفروض يظهر تاني"
adb shell am force-stop com.wared.app
sleep 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
shot after_reopen
T=$(texts)
echo "REOPEN-SCREEN: $T"
case "$T" in
  *"تحديث جديد متوفر"*) echo "LATER-NOT-RESPECTED"; LATER_OK=0 ;;
  *) echo "LATER-OK"; LATER_OK=1 ;;
esac

echo "=== الفحص اليدوي من الإعدادات"
adb shell settings put secure install_non_market_apps 1 >/dev/null 2>&1
tap_frac 10 9
sleep 3
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 2; }
swipe_up; swipe_up
tap_text "تحديث التطبيق"
sleep 3
wait_text "يتوفر إصدار جديد" 15
shot manual_check
echo "MANUAL-SCREEN: $(texts)"
tap_text "تنزيل وتثبيت" || tap_frac 50 29
INSTALLER=0
for _i in $(seq 1 40); do
  focus=$(adb shell dumpsys window 2>/dev/null | tr -d '\r' | grep -m1 mCurrentFocus)
  case "$focus" in *packageinstaller*|*permissioncontroller*) INSTALLER=1; echo "INSTALLER-UP"; break ;; esac
  sleep 3
done
shot installer
# التثبيت: بنضغط زرار التثبيت، وبنتأكد إن رقم الإصدار اتغيّر فعلاً. لو ما اتغيّرش
# بنعيد الضغط — مرة الضغط اللي فاتت كانت بتضيع والنسخة تفضل زي ما هي.
AFTER_VER=$(version_now)
for _try in 1 2 3; do
  if [ "$AFTER_VER" = "$TARGET" ]; then break; fi
  tap_text "تحديث" || tap_text "Update" || tap_text "تثبيت" || tap_text "Install" || adb shell input keyevent 66
  for _w in $(seq 1 20); do
    sleep 3
    AFTER_VER=$(version_now)
    if [ "$AFTER_VER" = "$TARGET" ]; then break; fi
    # ممكن يظهر مربع «تثبيت» تاني أو زرار «فتح» بعد التثبيت
    tap_text "فتح" >/dev/null 2>&1 || true
  done
  echo "TRY $_try -> AFTER: $AFTER_VER"
done
if [ "$AFTER_VER" = "$TARGET" ]; then
  adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
fi
sleep 6
shot after_install
echo "AFTER: $AFTER_VER"

echo "=== بعد التحديث: مفيش إشعار"
adb shell am force-stop com.wared.app
sleep 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
shot after_update_open
T2=$(texts)
echo "AFTER-UPDATE-SCREEN: $T2"
case "$T2" in
  *"تحديث جديد متوفر"*) echo "NOTICE-AFTER-UPDATE: yes" ;;
  *) echo "NOTICE-AFTER-UPDATE: no" ;;
esac

echo "=== النتيجة: BEFORE=$(version_now) LATER_OK=$LATER_OK NOTICE=$NOTICE AFTER=$AFTER_VER TARGET=$TARGET"
if [ "$NOTICE" = "1" ] && [ "$LATER_OK" = "1" ] && [ "$AFTER_VER" = "$TARGET" ]; then
  echo "NOTICE-PROOF-OK"
  exit 0
fi
echo "NOTICE-PROOF-FAILED"
exit 1
