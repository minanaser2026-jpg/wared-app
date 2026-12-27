#!/usr/bin/env bash
# قائمة الانحدار (regression) اللي لازم تكون خضراء قبل أي إعلان نسخة.
# الاستخدام: regression.sh <apk> <test-manifest-url>
# بيطبع PASS/FAIL لكل بند وبيرجع كود 0 لو كله أخضر.
set +e
mkdir -p screenshots
N=0
RES=screenshots/regression.txt
: > "$RES"
shot() { N=$((N+1)); local f="screenshots/rg_$(printf %02d "$N")_$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $1"; return 0; }; sleep 2; done; }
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
MANIFEST="$2"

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

adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 10
wait_text() { local l="$1" n="${2:-12}" i; for i in $(seq 1 "$n"); do has "$(texts)" "$l" && return 0; sleep 2; done; return 1; }
wait_text "ابدأ" 15 || wait_text "تخطي" 5
tap_text "تخطي" || tap_text "ابدأ الآن"; sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"; sleep 5

echo "=== ١) شريط التنقل ما بيغطيش آخر عنصر"
NAV_OK=1
for tab in "الرئيسية" "الفواتير" "الأصناف" "التقارير"; do
  go_home; tap_text "$tab"; sleep 2
  for k in 1 2 3 4; do swipe_up; done
  R=$(nav_check); echo "NAV[$tab]=$R"
  CB=$(echo "$R" | awk '{print $1}'); NT=$(echo "$R" | awk '{print $2}')
  if [ -n "$CB" ] && [ -n "$NT" ] && [ "$CB" -le "$NT" ]; then :; else NAV_OK=0; echo "OVERLAP[$tab] content=$CB nav=$NT"; fi
  shot "nav_$tab"
done
[ "$NAV_OK" = "1" ] && rec "شريط التنقل ما بيغطيش آخر عنصر في التابات" "PASS" || rec "شريط التنقل ما بيغطيش آخر عنصر في التابات" "FAIL"

echo "=== ٢) حالة المزامنة بعد تسجيل الدخول"
go_home; tap_text "settings" || true; sleep 2
tap_text "المزامنة السحابية"; sleep 3
tap_text "إنشاء حساب" || true; sleep 2
fill 0 "rg$(date +%s)@example.com"; fill 1 "Wared2026qa"
tap_text "إنشاء حساب"; sleep 18
tap_text "زامن الآن"; sleep 12
T=$(texts)
if has "$T" "سجل الدخول أولاً"; then rec "المزامنة: مش بتطلب تسجيل دخول وهي مسجّلة" "FAIL — $T"; else rec "المزامنة: مش بتطلب تسجيل دخول وهي مسجّلة" "PASS"; fi
shot sync_state

echo "=== ٣) إشعار التحديث عند الفتح وبعد الرجوع من الخلفية"
adb shell am force-stop com.wared.app >/dev/null 2>&1; sleep 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
A=0; for i in $(seq 1 20); do T=$(texts); has "$T" "تحديث جديد متوفر" && { A=1; break; }; sleep 2; done
shot update_cold
[ "$A" = "1" ] && rec "إشعار التحديث عند الفتح (بدون الإعدادات)" "PASS" || rec "إشعار التحديث عند الفتح (بدون الإعدادات)" "FAIL — $(texts)"
adb shell input keyevent 3; sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
B=0; for i in $(seq 1 20); do T=$(texts); has "$T" "تحديث جديد متوفر" && { B=1; break; }; sleep 2; done
shot update_resume
[ "$B" = "1" ] && rec "إشعار التحديث بعد الرجوع من الخلفية" "PASS" || rec "إشعار التحديث بعد الرجوع من الخلفية" "FAIL — $(texts)"

echo "=== ٤) زر الرجوع"
adb shell input keyevent 4; sleep 2
T=$(texts)
has "$T" "تحب تقفل وارد" && rec "الرجوع على الرئيسية بيسأل قبل الخروج" "PASS" || rec "الرجوع على الرئيسية بيسأل قبل الخروج" "FAIL — $T"
tap_text "كمّل شغل" || true; sleep 1
go_home; tap_text "settings" || true; sleep 2
adb shell input keyevent 4; sleep 2
T=$(texts)
if has "$T" "تحب تقفل وارد"; then rec "الرجوع من الإعدادات بيفضل جوه التطبيق" "FAIL — $T"; else rec "الرجوع من الإعدادات بيفضل جوه التطبيق" "PASS"; fi
shot back_settings

echo "=== ٥) صفوف الإعدادات بتفتح شيت فيه الاختيار الحالي"
go_home; tap_text "settings" || true; sleep 2
tap_text "الضريبة"; sleep 2
T=$(texts); shot settings_sheet
if has "$T" "شامل" || has "$T" "تُضاف"; then rec "صف الضريبة بيفتح شيت اختيار" "PASS"; else rec "صف الضريبة بيفتح شيت اختيار" "FAIL — $T"; fi
adb shell input keyevent 4; sleep 1

echo "=== ٧) اسم المحل بيتحدّث على الرئيسية"
go_home; tap_text "settings" || true; sleep 2
tap_text "بيانات المحل" || tap_text "تعديل بيانات المحل"; sleep 3
fill 0 "Nour Store"
tap_text "حفظ"; sleep 3
go_home; sleep 2
T=$(texts); shot shop_name
has "$T" "Nour Store" && rec "اسم المحل بيتحدّث على الرئيسية من غير تحديث يدوي" "PASS" || rec "اسم المحل بيتحدّث على الرئيسية من غير تحديث يدوي" "FAIL — $T"

echo "=== ٨) مكوّنات البناء موجودة (خط الشعار وخط الأيقونات والأصول)"
APKDIR=$(dirname "$APK")
if unzip -l "$APK" 2>/dev/null | grep -qi "MaterialSymbols"; then rec "خط الأيقونات موجود في البناء" "PASS"; else rec "خط الأيقونات موجود في البناء" "FAIL"; fi
if unzip -l "$APK" 2>/dev/null | grep -qi "Rubik"; then rec "خط الكتابة (Rubik) موجود في البناء" "PASS"; else rec "خط الكتابة (Rubik) موجود في البناء" "FAIL"; fi
if unzip -l "$APK" 2>/dev/null | grep -qi "flutter_assets/assets"; then rec "أصول التطبيق موجودة في البناء" "PASS"; else rec "أصول التطبيق موجودة في البناء" "FAIL"; fi

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES"); P=$(grep -c '|PASS' "$RES")
echo "REGRESSION pass=$P fail=$F"
[ "$F" = "0" ] && echo "REGRESSION-GREEN" || echo "REGRESSION-RED"
