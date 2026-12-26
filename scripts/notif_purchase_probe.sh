#!/usr/bin/env bash
# فحص الإشعارات وشاشة المشتريات على محاكي حقيقي.
# التطبيق لازم يكون مبني بـ--dart-define=WALK=true (نفس نسخة المسار).
set +e
mkdir -p screenshots
N=0
EMAIL="waredqa$(date +%s)@example.com"
PASS="Wared!2026qa"

shot() { N=$((N+1)); adb exec-out screencap -p > "screenshots/auth_$(printf %02d "$N")_$1.png" 2>/dev/null; echo "SHOT $(printf %02d "$N") $1"; }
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
    if box(n) and (norm(n.get('text')) == want or norm(n.get('content-desc')) == want): out(n); raise SystemExit(0)
for n in nodes:
    if box(n) and (want in norm(n.get('text')) or want in norm(n.get('content-desc'))): out(n); raise SystemExit(0)
raise SystemExit(1)
PY
}
tap_text() {
  local label="$1" c
  for i in 1 2 3; do
    dump; c=$(center_of "$label")
    if [ -n "$c" ]; then echo "TAP «$label» $c"; adb shell input tap $c; sleep 2; return 0; fi
    sleep 2
  done
  echo "FAIL «$label»"; echo "SCREEN-NOW: $(texts)"; return 1
}
tap_region() {
  local c
  dump
  c=$(python3 - "$@" <<'PY'
import sys, re, xml.etree.ElementTree as ET
x1, y1, x2, y2 = map(int, sys.argv[1:5])
try: t = ET.parse('/tmp/ui.xml')
except Exception: raise SystemExit(1)
best = None
for n in t.iter('node'):
    if n.get('clickable') != 'true': continue
    m = re.findall(r'\d+', n.get('bounds') or '')
    if len(m) != 4: continue
    a, b, c, d = map(int, m)
    if a >= x1 and b >= y1 and c <= x2 and d <= y2:
        if best is None or b < best[1]: best = ((a + c) // 2, (b + d) // 2)
if best: print(f'{best[0]} {best[1]}'); raise SystemExit(0)
raise SystemExit(1)
PY
)
  if [ -n "$c" ]; then echo "TAP region($*) $c"; adb shell input tap $c; sleep 2; return 0; fi
  echo "MISS region($*)"; return 1
}
wait_app() {
  for i in $(seq 1 25); do
    if adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus.*com.wared.app"; then echo "APP IN FOREGROUND"; return 0; fi
    sleep 1
  done
  echo "APP NOT IN FOREGROUND"; return 1
}
open_sync() {
  wait_app
  tap_text "settings"
  tap_text "المزامنة السحابية"
}

echo "=== [notif+purchases] تثبيت وتشغيل"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am force-stop com.wared.app
adb shell am start -W -n com.wared.app/.MainActivity >/dev/null 2>&1
wait_app
sleep 8

echo "=== [notif] الإعدادات → الإشعارات"
tap_text "settings"
tap_text "\u0627\u0644\u0625\u0634\u0639\u0627\u0631\u0627\u062a"
sleep 3
shot 01_notifications_screen
T=$(texts); echo "NOTIF-SCREEN: $T"
echo "$T" | grep -q "FCM" && echo "CHECK-OK fcm token block" || echo "CHECK-MISS fcm token block"

echo "=== [notif] إشعار تجريبي + شريط الإشعارات"
tap_text "\u062c\u0631\u0651\u0628 \u0625\u0634\u0639\u0627\u0631"
sleep 4
adb shell cmd statusbar expand-notifications
sleep 3
shot 02_notification_shade
echo "SHADE-TEXTS: $(texts)"
adb shell cmd statusbar collapse
sleep 2

echo "=== [notif] تشغيل التذكير اليومي"
tap_text "\u062a\u0630\u0643\u064a\u0631 \u064a\u0648\u0645\u064a"
sleep 3
shot 03_daily_reminder_on
echo "REMINDER-TEXTS: $(texts)"

echo "=== [purchases] المشتريات"
back
tap_text "\u0627\u0644\u0645\u0634\u062a\u0631\u064a\u0627\u062a"
sleep 3
shot 04_purchases_empty
echo "PURCHASES-EMPTY: $(texts)"

echo "=== [purchases] فاتورة شراء جديدة"
tap_text "\u0641\u0627\u062a\u0648\u0631\u0629 \u0634\u0631\u0627\u0621 \u062c\u062f\u064a\u062f\u0629"
sleep 3
shot 05_new_purchase
echo "NEW-PURCHASE: $(texts)"
tap_text "\u0625\u0636\u0627\u0641\u0629 \u0635\u0646\u0641"
sleep 3
shot 06_item_picker
echo "PICKER: $(texts)"
tap_text "\u0632\u064a\u062a \u0639\u0627\u0641\u064a\u0629"
sleep 3
tap_text "\u0625\u0636\u0627\u0641\u0629 \u0635\u0646\u0641"
sleep 3
tap_text "\u0633\u0643\u0631"
sleep 3
shot 07_purchase_lines
echo "LINES: $(texts)"
tap_text "\u062d\u0641\u0638 \u0641\u0627\u062a\u0648\u0631\u0629 \u0627\u0644\u0634\u0631\u0627\u0621"
sleep 5
shot 08_purchases_list_after
T=$(texts); echo "PURCHASES-AFTER: $T"
echo "$T" | grep -q "\u0627\u0644\u0645\u0634\u062a\u0631\u064a\u0627\u062a" && echo "CHECK-OK purchases list" || echo "CHECK-MISS purchases list"

echo "=== [purchases] تفاصيل الفاتورة"
tap_region 0 700 1080 2000
sleep 3
shot 09_purchase_detail
echo "PURCHASE-DETAIL: $(texts)"

echo "=== [stock] المخزون اتزود؟"
back
back
tap_text "inventory_2"
sleep 3
shot 10_items_after_purchase
echo "ITEMS-AFTER: $(texts)"
echo "صور: $(ls screenshots/*.png 2>/dev/null | wc -l)"
