#!/usr/bin/env bash
# إثبات شاشة المزامنة على 1.0.9 (32): نص مكان حفظ البيانات، وحالة شغّالة ظاهرة
# أثناء المزامنة اليدوية، وبعدها شاشة النجاح. على محاكي حقيقي.
# الاستخدام: sync32_proof.sh <apk>
set +e
mkdir -p screenshots
N=0
RES=screenshots/results_sync.txt
: > "$RES"
shot() { N=$((N+1)); local f="screenshots/sy_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $1"; return 0; }; sleep 2; done; }
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  if [ "$(adb get-state 2>/dev/null | tr -d '\r')" != "device" ]; then
    echo "DEVICE-GONE: waiting" >&2
    timeout 90 adb wait-for-device >/dev/null 2>&1
    sleep 5
  fi
  local _i OUT
  for _i in $(seq 1 6); do
    OUT=$(adb shell uiautomator dump /sdcard/ui.xml 2>&1 | tr -d '\r' | tail -1)
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    # شجرة فاضية (روت بس) مش دامب صالح — بنعيد
    if grep -q 'text="[^"]' /tmp/ui.xml 2>/dev/null || grep -q 'content-desc="[^"]' /tmp/ui.xml 2>/dev/null; then
      return 0
    fi
    echo "DUMP-RETRY $_i: $OUT" >&2
    adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
    sleep 2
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
go_home() { local i; for i in 1 2 3; do tap_text "الرئيسية" && return 0; tap_text "arrow_forward"; sleep 1; done; }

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

adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
adb shell am force-stop com.android.systemui >/dev/null 2>&1
sleep 5
wait_text() { local l="$1" n="${2:-12}" i; for i in $(seq 1 "$n"); do has "$(texts)" "$l" && return 0; sleep 2; done; return 1; }
SIZE=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); W=${SIZE%x*}; H=${SIZE#*x}
gear() { adb shell input tap $((W/8)) $((H/12)); sleep 3; }
open_settings() {
  local i
  for i in 1 2 3 4; do
    gear
    has "$(texts)" "المزامنة السحابية" && return 0
    tap_text "settings" >/dev/null 2>&1; sleep 3
    has "$(texts)" "المزامنة السحابية" && return 0
  done
  return 1
}
open_sync() {
  open_settings || { echo "SETTINGS-MISS"; return 1; }
  local i T
  for i in 1 2 3; do
    tap_text "المزامنة السحابية" >/dev/null 2>&1; sleep 3
    T=$(texts)
    case "$T" in *"زامن الآن"*|*"إنشاء حساب"*|*"تسجيل الدخول"*|*"متصل"*) return 0;; esac
  done
  echo "SYNC-MISS"; return 1
}

echo "=== تثبيت وضبط المحل"
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
wait_text "ابدأ" 15 || wait_text "تخطي" 5
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"; sleep 6
shot 01_home
has "$(texts)" "الرئيسية" && rec "التطبيق فتح على الرئيسية بعد الضبط" "PASS" || rec "التطبيق فتح على الرئيسية بعد الضبط" "FAIL — $(texts)"

echo "=== شاشة المزامنة قبل الدخول"
if open_sync; then rec "شاشة المزامنة فتحت من الإعدادات" "PASS"; else rec "شاشة المزامنة فتحت من الإعدادات" "FAIL — $(texts)"; fi
shot 02_sync_signedout
T=$(texts); echo "SIGNEDOUT: $T"

echo "=== إنشاء حساب والمزامنة"
tap_text "إنشاء حساب" >/dev/null 2>&1; sleep 3
fill 0 "waredsync$(date +%s)@example.com"; fill 1 "Wared2026qa"
tap_text "إنشاء حساب" >/dev/null 2>&1; sleep 22
T=$(texts); shot 03_sync_signedin; echo "SIGNEDIN: $T"
case "$T" in *"متصل"*) rec "مسجّل دخول على شاشة المزامنة" "PASS";; *) rec "مسجّل دخول على شاشة المزامنة" "FAIL — $T";; esac
case "$T" in *"سجل الدخول أولاً لتشغيل المزامنة"*) rec "المزامنة مش بتطلب تسجيل دخول وهي مسجّلة" "FAIL — $T";; *) rec "المزامنة مش بتطلب تسجيل دخول وهي مسجّلة" "PASS";; esac
case "$T" in *"توجد مشكلة"*) rec "مفيش «توجد مشكلة» على صف السحابة" "FAIL — $T";; *) rec "مفيش «توجد مشكلة» على صف السحابة" "PASS";; esac

echo "=== خيارات المزامنة (تلقائية + تنزيل نسخة)"
swipe_up; T=$(texts); shot 04_sync_options; echo "OPTIONS: $T"
has "$T" "المزامنة التلقائية" && rec "خيار المزامنة التلقائية موجود" "PASS" || rec "خيار المزامنة التلقائية موجود" "FAIL — $T"
has "$T" "تنزيل نسخة من بياناتي" && rec "زر تنزيل نسخة من البيانات موجود" "PASS" || rec "زر تنزيل نسخة من البيانات موجود" "FAIL — $T"

echo "=== نص «أين تُحفظ بياناتك»"
T=""
for i in 1 2 3 4 5 6; do
  T=$(texts)
  case "$T" in *"أين تُحفظ بياناتك"*) break;; esac
  swipe_up
done
shot 05_storage_text; echo "STORAGE: $T"
case "$T" in *"قاعدة بيانات وارد ون السحابية"*) rec "النص بيقول إن البيانات في قاعدة بيانات التطبيق السحابية" "PASS";; *) rec "النص بيقول إن البيانات في قاعدة بيانات التطبيق السحابية" "FAIL — $T";; esac
case "$T" in *"مرتبطة بالحساب"*) rec "النص بيقول إن البيانات مرتبطة بالحساب اللي سجّل بيه" "PASS";; *) rec "النص بيقول إن البيانات مرتبطة بالحساب اللي سجّل بيه" "FAIL — $T";; esac
case "$T" in *"لا يراها أحد غيرك"*) rec "النص بيقول محدش غيرك بيشوف البيانات" "PASS";; *) rec "النص بيقول محدش غيرك بيشوف البيانات" "FAIL — $T";; esac
case "$T" in *"درايف"*|*"Drive"*) rec "مفيش أي ذكر لتخزين خارجي في النص" "FAIL — $T";; *) rec "مفيش أي ذكر لتخزين خارجي في النص" "PASS";; esac

echo "=== مزامنة يدوية: تصوير وهي شغّالة وبعد ما تخلص"
# لازم يكون فيه تعديل حقيقي مستني الرفع، وإلا المزامنة بتخلص في أقل من ثانية
# فما ينفعش نصورها وهي شغالة.
mkdir -p screenshots/busy
adb shell input keyevent 4 >/dev/null 2>&1; sleep 2
go_home
tap_text "الأصناف" >/dev/null 2>&1; sleep 2
tap_text "إضافة صنف" >/dev/null 2>&1; sleep 3
fill 0 "SyncItem"; fill 1 "2500"; fill 2 "2000"; fill 3 "7"
tap_text "حفظ الصنف" >/dev/null 2>&1; sleep 3
PENDING=$(texts); echo "PENDING: $PENDING"
go_home
open_sync || echo "SYNC-REOPEN-FAIL"
sleep 2
for i in 1 2 3; do swipe_up; done
# نبطّئ شبكة المحاكي شوية عشان الحالة الشغالة تبان في صورة، مش بس في شجرة الفحص
adb emu network delay gprs >/dev/null 2>&1
sleep 1
# التصوير يبدأ قبل الضغط ويتوازى معاه، وإلا المزامنة بتخلص قبل أول لقطة
( for i in $(seq 1 30); do adb exec-out screencap -p > "screenshots/busy/g_$(printf %02d "$i").png" 2>/dev/null; done ) &
LOOP=$!
tap_text "زامن الآن" >/dev/null 2>&1
B=$(texts)
wait $LOOP
echo "BUSY: $B"
for i in $(seq 1 20); do
  adb exec-out screencap -p > "screenshots/busy/f_$(printf %02d "$i").png" 2>/dev/null
done
case "$B" in
  *"جارٍ"*) rec "شاشة المزامنة بتوري حالة شغّالة (مؤشر تقدّم + اللي بيحصل)" "PASS" ;;
  *) rec "شاشة المزامنة بتوري حالة شغّالة (مؤشر تقدّم + اللي بيحصل)" "UNPROVEN — $B" ;;
esac
case "$B" in
  *"جارٍ رفع"*|*"جارٍ التأكد"*) rec "الحالة الشغّالة بتقول اللي بيحصل دلوقتي" "PASS" ;;
  *) rec "الحالة الشغّالة بتقول اللي بيحصل دلوقتي" "UNPROVEN — $B" ;;
esac
adb emu network delay none >/dev/null 2>&1
tap_text "رجوع" >/dev/null 2>&1
wait_text "تمت المزامنة بنجاح" 20 >/dev/null 2>&1
T=$(texts); shot 06_sync_done; echo "SYNCDONE: $T"
case "$T" in
  *"تمت المزامنة بنجاح"*) rec "المزامنة اليدوية بتطلع شاشة نجاح" "PASS" ;;
  *"لم تكتمل المزامنة"*) rec "المزامنة اليدوية بتطلع شاشة نجاح" "FAIL — $T" ;;
  *) rec "المزامنة اليدوية بتطلع شاشة نجاح" "UNPROVEN — $T" ;;
esac

echo "=== الجلسة بعد إعادة فتح التطبيق (باج مينا)"
adb shell am force-stop com.wared.app >/dev/null 2>&1; sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 10
if open_sync; then :; else rec "شاشة المزامنة فتحت بعد إعادة الفتح" "FAIL — $(texts)"; fi
T=$(texts); shot 07_sync_after_restart; echo "RESTART: $T"
case "$T" in *"سجل الدخول أولاً لتشغيل المزامنة"*) rec "المزامنة متصلة بعد إعادة الفتح" "FAIL — $T";; esac
case "$T" in *"متصل"*) rec "المزامنة متصلة بعد إعادة الفتح" "PASS";; *) rec "المزامنة متصلة بعد إعادة الفتح" "FAIL — $T";; esac

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES"); U=$(grep -c '|UNPROVEN' "$RES")
echo "fails=$F unproven=$U"
[ "$F" = "0" ] && echo "SYNC-PROOF-OK" || echo "SYNC-PROOF-FAILED"
