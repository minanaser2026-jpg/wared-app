#!/usr/bin/env bash
# إثبات كشف الدولة أول تشغيل على محاكي حقيقي:
#   ١) جهاز سعودي (ar-SA) + تثبيت جديد → الدولة السعودية وضريبة 15% وعملة ر.س.
#   ٢) نفس الجهاز بعد تغيير اللغة لمصر (ar-EG) + تثبيت جديد → مصر و14% وج.م.
#   ٣) مستخدم عنده بيانات بالفعل: تغيير لغة الجهاز لـ ar-SA وفتح التطبيق → بلده ما بيتغيّرش.
# الاستخدام: country_proof.sh <apk>
set +e
mkdir -p screenshots
N=0
RES=screenshots/country_results.txt
: > "$RES"
shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/country_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }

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
  dump >/dev/null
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
def box(n):
    m = re.findall(r'\d+', n.get('bounds') or '')
    return tuple(map(int, m)) if len(m) == 4 else None
for n in t.iter('node'):
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want):
        b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
for n in t.iter('node'):
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))):
        b = box(n); print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}'); raise SystemExit(0)
raise SystemExit(1)
PY
}
tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump >/dev/null; c=$(center_of "$label")
    if [ -n "$c" ]; then adb shell input tap $c; sleep 2; return 0; fi
    sleep 1
  done
  echo "MISS «$label»"; return 1
}
tap_edit() {
  dump >/dev/null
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
b = edits[idx]; print(f'{(b[0]+b[2])//2} {(b[1]+b[3])//2}')
PY2
}
fill() {
  local idx="$1" s="$2" c
  c=$(tap_edit "$idx"); [ -z "$c" ] && return 1; [ "${c#NO-EDIT}" != "$c" ] && return 1
  adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 1
}
set_locale() {  # ar-SA / ar-EG
  adb root >/dev/null 2>&1; sleep 2
  adb shell setprop persist.sys.locale "$1" >/dev/null 2>&1
  adb shell settings put system system_locales "$1" >/dev/null 2>&1
  adb shell setprop ctl.restart zygote >/dev/null 2>&1
  sleep 25
  timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
  echo "LOCALE=$(adb shell getprop persist.sys.locale | tr -d '\r') system=$(adb shell settings get system system_locales | tr -d '\r')"
  sleep 5
}
record() { echo "$1|$2" >> "$RES"; echo "$1|$2"; }

setup_store() {
  adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
  sleep 14
  tap_text "تخطي" || tap_text "ابدأ الآن"
  sleep 2
  fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
  tap_text "ابدأ"
  sleep 5
}

open_country_row() {  # يرجع نص صف الدولة من الإعدادات
  tap_text "settings" || adb shell input tap 108 216
  sleep 3
  texts
}

APK="$1"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1

echo "=== ١) جهاز سعودي: تثبيت جديد"
set_locale ar-SA
adb uninstall com.wared.app >/dev/null 2>&1
adb install -r -d "$APK" 2>&1 | tail -1
setup_store
shot 01_sa_home
T=$(open_country_row)
echo "SA-SETTINGS: $T"
case "$T" in *"السعودية"*) record "كشف الدولة: جهاز سعودي" "PASS" ;; *) record "كشف الدولة: جهاز سعودي" "FAIL — $T" ;; esac
case "$T" in *"15%"*) record "ضريبة 15% للسعودية" "PASS" ;; *) record "ضريبة 15% للسعودية" "FAIL — $T" ;; esac
case "$T" in *"ر.س"*) record "عملة ر.س للسعودية" "PASS" ;; *) record "عملة ر.س للسعودية" "FAIL — $T" ;; esac
shot 02_sa_settings

echo "=== ٢) تغيير اللغة لمصر مع نفس البيانات: البلد ما بيتغيّرش"
set_locale ar-EG
adb shell am force-stop com.wared.app >/dev/null 2>&1
sleep 2
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 10
T=$(open_country_row)
echo "KEEP-SETTINGS: $T"
case "$T" in *"السعودية"*) record "مستخدم عنده بيانات: بلده ما اتغيّرش بعد تغيير لغة الجهاز" "PASS" ;; *) record "مستخدم عنده بيانات: بلده ما اتغيّرش" "FAIL — $T" ;; esac
shot 03_keep_country

echo "=== ٣) جهاز مصري: تثبيت جديد"
adb uninstall com.wared.app >/dev/null 2>&1
adb install -r -d "$APK" 2>&1 | tail -1
setup_store
shot 04_eg_home
T=$(open_country_row)
echo "EG-SETTINGS: $T"
case "$T" in *"مصر"*) record "كشف الدولة: جهاز مصري" "PASS" ;; *) record "كشف الدولة: جهاز مصري" "FAIL — $T" ;; esac
case "$T" in *"14%"*) record "ضريبة 14% لمصر" "PASS" ;; *) record "ضريبة 14% لمصر" "FAIL — $T" ;; esac
case "$T" in *"ج.م"*) record "عملة ج.م لمصر" "PASS" ;; *) record "عملة ج.م لمصر" "FAIL — $T" ;; esac
shot 05_eg_settings

echo "=== النتيجة"
cat "$RES"
F=$(grep -c '|FAIL' "$RES"); echo "fails=$F"
[ "$F" = "0" ] && echo "COUNTRY-PROOF-OK" || echo "COUNTRY-PROOF-FAILED"
