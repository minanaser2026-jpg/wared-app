#!/usr/bin/env bash
# إثبات شاشة نتيجة المزامنة + زر + في شريط التنقل، على محاكي حقيقي:
#   ١) حساب جديد على السحابة، تسجيل دخول حقيقي.
#   ٢) إضافة صنف محليًا، وبعدها «زامن الآن» → شاشة «تمت المزامنة بنجاح» بصورة.
#   ٣) وضع الطيران، «زامن الآن» → شاشة «لم تكتمل المزامنة» بصورة.
#   ٤) زر + في النص → شاشة «فاتورة جديدة» بصورة.
# الاستخدام: sync_proof.sh <apk> [email] [password]
set +e
mkdir -p screenshots
N=0
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/sync_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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

# زر + في وسط شريط التنقل: مركزه على ارتفاع ٤٦ نقطة من تحت (٧٢ شريط + ١٠ هامش)
tap_center_add() {
  local size w h dpi dens x y
  size=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  w=$(echo "$size" | cut -dx -f1); h=$(echo "$size" | cut -dx -f2)
  dpi=$(adb shell wm density 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}')
  dens=$(python3 -c "print(float('${dpi:-420}')/160)")
  x=$(( ${w%.*} / 2 ))
  y=$(python3 -c "print(int(${h%.*} - 46*$dens))")
  echo "TAP center-add -> $x $y (dpi=$dpi)"
  adb shell input tap "$x" "$y"; sleep 3
}

version_now() { adb shell dumpsys package com.wared.app 2>/dev/null | tr -d '\r' | grep -m1 versionName | awk -F= '{print $2}' | awk '{print $1}'; }

APK="$1"
EMAIL="${2:-waredqa$(date +%s)@example.com}"
PASS="${3:-Wared2026qa}"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1

echo "=== تثبيت النسخة"
ls -la "$APK" || { echo "APK MISSING"; exit 1; }
adb install -r -d "$APK" 2>&1 | tail -2
echo "VERSION: $(version_now)"

echo "=== أول فتح وبيانات المحل"
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 12
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
shot store_filled
tap_text "ابدأ"
sleep 5
shot home

echo "=== الإعدادات ← المزامنة السحابية"
tap_frac 10 9
sleep 3
swipe_up() { adb shell input swipe 540 1900 540 700 300; sleep 2; }
tap_text "المزامنة السحابية" || { swipe_up; tap_text "المزامنة السحابية"; }
sleep 3
shot sync_signin
echo "SIGNIN-SCREEN: $(texts)"

echo "=== إنشاء حساب جديد على السحابة"
tap_text "إنشاء حساب" || tap_text "ليس لديك حساب؟ أنشئ حسابًا"
sleep 2
fill 0 "$EMAIL"; fill 1 "$PASS"
shot signin_filled
tap_text "إنشاء حساب"
SIGNED=0
for _i in $(seq 1 30); do
  t=$(texts)
  case "$t" in
    *"زامن الآن"*) SIGNED=1; echo "SIGNED-IN"; break ;;
    *"غير صحيح"*|*"مستخدم في حساب"*) echo "AUTH-FAILED: $t"; break ;;
  esac
  sleep 2
done
shot after_signin
if [ "$SIGNED" != "1" ]; then echo "SYNC-PROOF-FAILED (sign-in)"; exit 1; fi

echo "=== صنف محلي قبل المزامنة (عشان الرقم يبان في النتيجة)"
adb shell input keyevent 4; sleep 2   # رجوع من شاشة المزامنة
adb shell input keyevent 4; sleep 2   # رجوع من الإعدادات
tap_text "الأصناف"
sleep 3
tap_text "إضافة صنف"
sleep 3
fill 0 "أرز"
fill 1 "2500"; fill 2 "1500"; fill 3 "20"; fill 4 "5"
shot item_filled
tap_text "حفظ الصنف"
sleep 3
shot after_item
echo "AFTER-ITEM: $(texts)"

echo "=== زامن الآن (والنت شغال)"
tap_frac 10 9
sleep 3
tap_text "المزامنة السحابية" || { swipe_up; tap_text "المزامنة السحابية"; }
sleep 3
tap_text "زامن الآن"
OK_STATE=0
for _i in $(seq 1 45); do
  t=$(texts)
  case "$t" in
    *"تمت المزامنة بنجاح"*) OK_STATE=1; echo "SUCCESS-STATE"; break ;;
    *"لم تكتمل المزامنة"*) echo "UNEXPECTED-FAILURE: $t"; break ;;
  esac
  sleep 2
done
shot sync_success
echo "SUCCESS-SCREEN: $(texts)"

echo "=== رجوع للرئيسية من شاشة النجاح"
tap_text "رجوع للرئيسية"
sleep 4
shot home_after_success

echo "=== فشل مقصود: وضع الطيران"
adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1
adb shell svc wifi disable >/dev/null 2>&1
adb shell svc data disable >/dev/null 2>&1
sleep 4
tap_frac 10 9
sleep 3
tap_text "المزامنة السحابية" || { swipe_up; tap_text "المزامنة السحابية"; }
sleep 3
tap_text "زامن الآن"
FAIL_STATE=0
for _i in $(seq 1 45); do
  t=$(texts)
  case "$t" in
    *"لم تكتمل المزامنة"*) FAIL_STATE=1; echo "FAILURE-STATE"; break ;;
    *"تمت المزامنة بنجاح"*) echo "UNEXPECTED-SUCCESS (offline!)"; break ;;
  esac
  sleep 2
done
shot sync_failure
echo "FAILURE-SCREEN: $(texts)"
adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1
adb shell svc wifi enable >/dev/null 2>&1
sleep 5

echo "=== رجوع للرئيسية من شاشة الفشل"
tap_text "رجوع للرئيسية"
sleep 4

echo "=== زر + في وسط شريط التنقل"
tap_center_add
sleep 3
NEWINV=0
for _i in $(seq 1 10); do
  t=$(texts)
  case "$t" in
    *"فاتورة جديدة"*) NEWINV=1; echo "NEW-INVOICE-SCREEN"; break ;;
  esac
  sleep 2
done
shot center_add
echo "CENTER-ADD-SCREEN: $(texts)"

echo "=== النتيجة: SUCCESS=$OK_STATE FAILURE=$FAIL_STATE CENTER_ADD=$NEWINV EMAIL=$EMAIL VERSION=$(version_now)"
if [ "$OK_STATE" = "1" ] && [ "$FAIL_STATE" = "1" ] && [ "$NEWINV" = "1" ]; then
  echo "SYNC-PROOF-OK"
  exit 0
fi
echo "SYNC-PROOF-FAILED"
exit 1
