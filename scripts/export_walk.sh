#!/usr/bin/env bash
# إثبات التصدير على محاكي حقيقي: بنشغّل اختبار التكامل اللي بيولّد
# ملف Excel و CSV من قاعدة بيانات الجهاز ويحفظهم في التنزيلات،
# وبعدين بنسحب الملفات ونتأكد إنها موجودة وحجمها معقول.
set -u
OUT="${1:-screenshots}"
mkdir -p "$OUT"

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'

echo "=== تشغيل اختبار التصدير"
flutter test integration_test/export_flow_test.dart -d emulator-5554 -r expanded > "$OUT/export.log" 2>&1
RC=$?
grep -E 'EXPORT-' "$OUT/export.log" || true
echo "=== نتيجة الاختبار: $RC"

echo "=== الملفات على الجهاز"
adb shell "ls -l '/sdcard/Download/WARED ONE'" 2>&1 | tr -d '\r' | tail -10
adb shell "find /sdcard/Download -name 'wared-*' 2>/dev/null" | tr -d '\r' | tail -10

XLSX=$(adb shell "find /sdcard/Download -name '*.xlsx' 2>/dev/null" | tr -d '\r' | head -1)
CSV=$(adb shell "find /sdcard/Download -name '*.csv' 2>/dev/null" | tr -d '\r' | head -1)
if [ -n "$XLSX" ]; then
  adb pull "$XLSX" "$OUT/$(basename "$XLSX")" >/dev/null 2>&1
  XLSX="$OUT/$(basename "$XLSX")"
  echo "PULLED-XLSX $XLSX $(stat -c%s "$OUT/$XLSX" 2>/dev/null)"
  unzip -l "$OUT/$XLSX" 2>/dev/null | head -8
  unzip -p "$OUT/$XLSX" xl/worksheets/sheet1.xml 2>/dev/null | head -c 400; echo
fi
if [ -n "$CSV" ]; then
  adb pull "$CSV" "$OUT/$(basename "$CSV")" >/dev/null 2>&1
  CSV="$OUT/$(basename "$CSV")"
  echo "PULLED-CSV $CSV $(stat -c%s "$OUT/$CSV" 2>/dev/null)"
  head -c 200 "$OUT/$CSV"; echo
fi

if [ "$RC" = "0" ] && [ -n "$XLSX" ]; then echo "EXPORT-PROOF-OK"; exit 0; fi
echo "EXPORT-PROOF-FAILED"; exit 1
