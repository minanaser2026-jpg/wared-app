#!/usr/bin/env bash
# إثبات التحديث فوق نسخة منشورة: بنثبّت 1.0.35 المنشورة، التطبيق القديم بيعمل
# قاعدته بنفسه، بنحط فيها بيانات، وبعدين بنثبّت النسخة الجديدة **فوقها** من غير
# إزالة تثبيت، ونتأكد إن البيانات عاشت والقاعدة اترقّت والتطبيق بيفتح.
#
# ده بالظبط اللي حصل مع المستخدم: كان عنده نسخة شغالة، أخد تحديث فوقها، ووقع.
set +e
NEW_APK="${1:?new apk path}"
OLD_APK="${2:?old apk path}"
PKG=com.wared.app
DB=/data/data/$PKG/databases/wared.db
mkdir -p screenshots

# بنسحب القاعدة مع ملفات الـ WAL بتاعتها: الكتابات الجديدة بتقع في الـ WAL
# قبل ما تتدمج، ولو سحبنا الملف لوحده هنقرا صورة قديمة.
pull_db() {
  local dest="$1"
  rm -rf "$dest"; mkdir -p "$dest"
  adb shell "ls $DB $DB-wal $DB-shm" >/dev/null 2>&1
  adb pull "$DB" "$dest/wared.db" >/dev/null 2>&1
  adb pull "$DB-wal" "$dest/wared.db-wal" >/dev/null 2>&1
  adb pull "$DB-shm" "$dest/wared.db-shm" >/dev/null 2>&1
  ls -l "$dest" 2>/dev/null | tail -4
}

echo "=== انتظار المحاكي"
adb wait-for-device
timeout 240 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done' || echo "BOOT-TIMEOUT"
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put global window_animation_scale 0 >/dev/null 2>&1
adb shell settings put global transition_animation_scale 0 >/dev/null 2>&1
adb shell settings put global animator_duration_scale 0 >/dev/null 2>&1
adb root >/dev/null 2>&1; sleep 3
adb shell am force-stop $PKG >/dev/null 2>&1

echo "=== ١) تثبيت النسخة المنشورة"
adb uninstall $PKG >/dev/null 2>&1
adb install -r "$OLD_APK" 2>&1 | tail -2 || { echo "INSTALL-OLD-FAILED"; exit 1; }
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1
sleep 30
adb exec-out screencap -p > screenshots/io_01_old_first_launch.png 2>/dev/null
adb shell am force-stop $PKG >/dev/null 2>&1
sleep 2

echo "=== ٢) القاعدة اللي عملها التطبيق القديم"
adb shell "ls -l $DB" || { echo "OLD-DB-MISSING"; exit 1; }
pull_db /tmp/io_before
python3 tools/check_old_db.py before /tmp/io_before/wared.db || exit 1

echo "=== ٣) بيانات حقيقية في قاعدة النسخة القديمة"
rm -f /tmp/seed.db
adb pull $DB /tmp/seed.db >/dev/null 2>&1
python3 tools/seed_old_db.py /tmp/seed.db || exit 1
adb shell "rm -f $DB-wal $DB-shm" >/dev/null 2>&1
adb push /tmp/seed.db $DB >/dev/null 2>&1
adb shell "chown \$(stat -c %u:%g /data/data/$PKG) /data/data/$PKG/databases/* 2>/dev/null" >/dev/null 2>&1
pull_db /tmp/io_seeded
python3 tools/check_old_db.py seeded /tmp/io_seeded/wared.db || exit 1

echo "=== ٤) تثبيت النسخة الجديدة فوق القديمة (من غير إزالة)"
adb install -r "$NEW_APK" 2>&1 | tail -2 || { echo "INSTALL-NEW-FAILED"; exit 1; }
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1
sleep 40
adb exec-out screencap -p > screenshots/io_02_new_after_upgrade.png 2>/dev/null
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1
echo "UI-TEXT> $(grep -o 'text="[^"]*"' /tmp/ui.xml 2>/dev/null | head -12 | tr '\n' ' ')"
adb shell am force-stop $PKG >/dev/null 2>&1
sleep 2

echo "=== ٥) القاعدة بعد الترقية"
pull_db /tmp/io_after
python3 tools/check_old_db.py after /tmp/io_after/wared.db || exit 1

echo "=== ٦) أخطاء قاعدة البيانات في اللوج"
adb logcat -d 2>/dev/null | grep -c "DatabaseException" | sed 's/^/DB-EXCEPTIONS> /'
adb logcat -d 2>/dev/null | grep "DatabaseException" | tail -3

echo "INSTALL-OVER-DONE"
