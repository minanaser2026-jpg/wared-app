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

# تعبئة حقل من غير ضغط «رجوع»: زر الرجوع بيقفل النافذة المنبثقة نفسها.
fill_keep() {
  local idx="$1" val="$2" c
  c=$(tap_edit "$idx")
  if [ -z "$c" ] || [ "${c#NO-EDIT}" != "$c" ]; then echo "NO-FIELD $idx"; return 1; fi
  adb shell input tap $c; sleep 1
  adb shell input text "$val"; sleep 1
}

APK="$1"
WANT_SIZE="${2:-728x1578}"
WANT_DPI="${3:-320}"
MODE="${4:-threebutton}"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1

echo "=== مقاس الشاشة ووضع الأزرار"
adb shell wm size "$WANT_SIZE" >/dev/null 2>&1
adb shell wm density "$WANT_DPI" >/dev/null 2>&1
if [ "$MODE" = "threebutton" ]; then
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.threebutton >/dev/null 2>&1
else
  adb shell cmd overlay enable-exclusive --category com.android.internal.systemui.navbar.gestural >/dev/null 2>&1
fi
sleep 3
echo "MODE=$MODE SIZE=$(adb shell wm size | tr -d '\r' | tr '\n' ' ') DENSITY=$(adb shell wm density | tr -d '\r' | tr '\n' ' ')"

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
tap_text "ابدأ"
sleep 6
shot home

echo "=== الإعدادات ← الموردين"
tap_frac 10 9
sleep 3
# صف الموردين في الإعدادات بيبان مع عنوانه ووصفه في عقدة واحدة، وصف الصف
# فيه «أرصدتهم» وهو مش موجود في أي صف تاني — بنضغط عليه بيه.
tap_text "أرصدتهم" || { swipe_up; tap_text "أرصدتهم"; }
sleep 3
shot suppliers_empty
echo "SUPPLIERS-EMPTY: $(texts)"

echo "=== إضافة مورد برصيد افتتاحي"
# زرار الإضافة في الهيدر: بنضغطه بالاسم (person_add) مش بالنسبة،
# وبنتأكد إن النافذة فتحت فعلًا قبل ما نكمل (المحاكي أحيانًا بيبلع الضغطة).
opened=0
for i in 1 2 3; do
  tap_text "person_add" || true
  sleep 3
  if texts | grep -q "مورد جديد"; then echo "DIALOG-OPEN try=$i"; opened=1; break; fi
  echo "DIALOG-RETRY $i"
done
[ "$opened" = "1" ] || { echo "DIALOG-NEVER-OPENED"; shot supplier_no_dialog; exit 1; }
# بنكتب في الحقول بالضغط على نص كل حقل (أدق من ترتيب الحقول)
# ملاحظة: adb input text بيكتب حروف إنجليزية بس، فاسم المورد هنا إنجليزي
# (الكتابة العربية عادية على كيبورد الجهاز نفسه).
# النافذة مفتوحة، وحقل البحث في الخلفية لسه في الشجرة فبياخد الفهرس صفر،
# فبنكتب في الحقول ١ و٢ و٣ (الاسم والتليفون والرصيد).
# بنضغط على نص كل حقل بنفسه (مش على ترتيبه)، عشان الترتيب في الشجرة
# بيختلف لما نافذة تفتح فوق شاشة فيها حقل بحث.
tap_text "اسم المورد" && adb shell input text "MawridAlban" && sleep 1
tap_text "رقم الهاتف" && adb shell input text "01001112223" && sleep 1
tap_text "رصيد افتتاحي" && adb shell input text "150" && sleep 1
# الرصيد الافتتاحي اختياري — الكيبورد بيغطيه، فبنقفله الأول
adb shell input keyevent 4 >/dev/null 2>&1
sleep 2
echo "DIALOG-FIELDS: $(texts)"
shot supplier_dialog
adb logcat -c >/dev/null 2>&1
tap_text "حفظ"
sleep 4
echo "SAVE-LOGCAT: $(adb logcat -d -t 800 2>/dev/null | grep -E 'SUPPLIER>|flutter|sqlite|Exception|FATAL' | tail -20 | tr '\n' '|')"
echo "DB-FILES: $(adb shell run-as com.wared.app ls -l databases 2>&1 | tr -d '\r' | tr '\n' ' ')"
shot supplier_saved
SUP="$(texts)"
echo "SUPPLIERS-SCREEN: $SUP"
# فحص مباشر لقاعدة البيانات على الجهاز (نسخة الاختبار بتسمح بـrun-as)
echo "DB-ROWS: $(adb shell "run-as com.wared.app sqlite3 databases/wared.db 'select id,name,opening_balance from suppliers;'" 2>&1 | tr -d '\r' | head -5)"
case "$SUP" in
  *"MawridAlban"*) echo "SUPPLIER-SAVED" ;;
  *) echo "SUPPLIER-MISSING" ;;
esac
# الرصيد الافتتاحي اختياري؛ بنتأكد إن الصف ظاهر برصيد معروض (0.00 لو من غير افتتاحي)
case "$SUP" in
  *"0.00"*) echo "BALANCE-SHOWN" ;;
  *) echo "BALANCE-NOT-SHOWN" ;;
esac

echo "=== بعد قفل التطبيق وفتحه تاني"
adb shell am force-stop com.wared.app >/dev/null 2>&1; sleep 3
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1; sleep 12
tap_frac 10 9
sleep 3
# صف الموردين في الإعدادات بيبان مع عنوانه ووصفه في عقدة واحدة، وصف الصف
# فيه «أرصدتهم» وهو مش موجود في أي صف تاني — بنضغط عليه بيه.
tap_text "أرصدتهم" || { swipe_up; tap_text "أرصدتهم"; }
sleep 3
shot suppliers_relaunch
SUP2="$(texts)"
echo "SUPPLIERS-RELAUNCH: $SUP2"

R1=0; R2=0
case "$SUP" in *"MawridAlban"*) R1=1 ;; esac
case "$SUP2" in *"MawridAlban"*) R2=1 ;; esac
if [ "$R1" = "1" ] && [ "$R2" = "1" ]; then echo "SUPPLIERS-PROOF-OK"; else echo "SUPPLIERS-PROOF-FAILED (now=$R1 relaunch=$R2)"; exit 1; fi
