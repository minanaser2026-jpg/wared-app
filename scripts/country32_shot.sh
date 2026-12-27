#!/usr/bin/env bash
# صورة شيت «الدولة والعملة» من 1.0.9 (32) على محاكي حقيقي: فوق وتحت، بكل الدول.
set +e
mkdir -p screenshots
shot() { local f="screenshots/$1.png"; for i in 1 2 3; do adb exec-out screencap -p > "$f" 2>/dev/null; [ -s "$f" ] && { echo "SHOT $1"; return 0; }; sleep 2; done; }
dump() {
  adb shell rm -f /sdcard/ui.xml >/dev/null 2>&1
  local i
  for i in 1 2 3 4; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    grep -q 'text="[^"]' /tmp/ui.xml 2>/dev/null && return 0
    sleep 2
  done
  return 1
}
texts() { dump >/dev/null || { echo NO-DUMP; return 1; }; python3 - <<'PY'
import xml.etree.ElementTree as ET
BIDI=dict.fromkeys(map(ord,'\u200e\u200f\u202a\u202b\u202c\u202d\u202e\u2066\u2067\u2068\u2069\ufeff'),None)
try: t=ET.parse('/tmp/ui.xml')
except Exception: print('NO-DUMP'); raise SystemExit
v=[]
for n in t.iter('node'):
    s=((n.get('text') or '').strip() or (n.get('content-desc') or '').strip()).translate(BIDI).strip()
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
raise SystemExit(1)
PY
}
tap_text() { local l="$1" c; for i in 1 2 3 4; do dump >/dev/null; c=$(center_of "$l"); [ -n "$c" ] && { adb shell input tap $c; sleep 2; return 0; }; sleep 1; done; return 1; }
swipe_up() { adb shell input swipe 360 1600 360 700 300; sleep 1; }
fill() { local i="$1" s="$2" c; dump >/dev/null; c=$(python3 - "$i" <<'PY'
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
PY
); [ -z "$c" ] && return 1; adb shell input tap $c; sleep 1; adb shell input text "$s"; sleep 1; adb shell input keyevent 4 >/dev/null 2>&1; sleep 1; }

APK="$1"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null|tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
# من غير التفعيل ده شجرة الفحص بترجع فاضية على Flutter (NO-DUMP)
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put system screen_off_timeout 1800000 >/dev/null 2>&1
adb shell svc power stayon true >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb install -r -d "$APK" 2>&1 | tail -1
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
tap_text "تخطي" || tap_text "ابدأ الآن"
sleep 2
fill 0 "Nour"; fill 1 "01000000000"; fill 2 "Minya"
tap_text "ابدأ"; sleep 6
shot 01_home

SIZE=$(adb shell wm size 2>/dev/null | tr -d '\r' | awk -F': ' '{print $2}'); W=${SIZE%x*}; H=${SIZE#*x}
echo "SIZE=$W x $H"
# الإعدادات: نضغط أيقونة الإعدادات ونتأكد إن الشاشة فتحت بصف معروف فيها
SETTINGS=0
for try in 1 2 3; do
  # الأول: صف «الإعدادات» بالنص، وبعدها أيقونة الإعدادات بالإحداثيات
  tap_text "الإعدادات" >/dev/null 2>&1
  sleep 4
  T=$(texts); echo "AFTER-SETTINGS-TAP: $T"
  case "$T" in *"الإصدار"*) SETTINGS=1; break;; esac
  adb shell input tap $((W/8)) $((H/12)); sleep 4
  T=$(texts); echo "AFTER-GEAR-TAP: $T"
  case "$T" in *"الإصدار"*) SETTINGS=1; break;; esac
  adb shell input keyevent 4 >/dev/null 2>&1; sleep 2
done
echo "SETTINGS-OPEN=$SETTINGS"
shot 02_settings
# «الدولة والعملة» من صفوف الإعدادات — بندوّر عليه ونتأكد إن الشيت فتح
OK=0
for k in 1 2 3 4; do
  if tap_text "الدولة والعملة"; then sleep 3; case "$(texts)" in *"مصر"*) OK=1; break;; esac; fi
  swipe_up
done
echo "SHEET-OPEN=$OK"
sleep 2
shot 03_country_sheet_top
T=$(texts); echo "SHEET: $T"
case "$T" in *"مصر"*) echo "SHEET-OPEN-OK";; *) echo "SHEET-OPEN-FAIL";; esac
adb shell input swipe 360 1500 360 600 400; sleep 2
shot 04_country_sheet_mid
adb shell input swipe 360 1500 360 600 400; sleep 2
shot 05_country_sheet_bottom
T=$(texts); echo "SHEET2: $T"
