#!/usr/bin/env bash
# مسار الدفعة والإرجاع بإيد adb: التطبيق شغال كتطبيق حقيقي (مش تحت flutter test)
# البيانات جاهزة من اختبار 03 (فاتورة نقدية). بنفتح الفواتير → الفاتورة → دفعة → إرجاع،
# وبنصوّر كل خطوة بـscreencap من بره التطبيق.
set +e
W=1080; H=2400
shot() { adb exec-out screencap -p > "screenshots/walk_$1.png" 2>/dev/null; echo "SHOT walk_$1"; }
dumpui() { adb shell uiautomator dump "/sdcard/$1.xml" >/dev/null 2>&1; adb pull "/sdcard/$1.xml" "screenshots/$1.xml" >/dev/null 2>&1; }

adb shell am force-stop com.wared.app
adb shell am start -n com.wared.app/.MainActivity >/dev/null 2>&1
sleep 8
shot 01_home
dumpui ui_home

# تاب الفواتير (ثاني عنصر من اليمين في الشريط السفلي)
adb shell input tap $((W*70/100)) $((H*94/100))
sleep 4
shot 02_invoices
dumpui ui_invoices

# أول فاتورة في القائمة
adb shell input tap $((W*50/100)) $((H*30/100))
sleep 4
shot 03_invoice_detail
dumpui ui_detail

# زرار الإيصال / الدفعة / الإرجاع — بنجرب أزرار الشريط السفلي للشاشة
adb shell input tap $((W*50/100)) $((H*90/100))
sleep 3
shot 04_after_tap
dumpui ui_after
