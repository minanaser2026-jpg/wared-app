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

# رسالة "التطبيق مش بيرد" بتظهر على المحاكي البطيء من اللانشر نفسه، مش من
# التطبيق. بنقفلها ونتأكد إن اللي في المقدمة فعلاً تطبيقنا، بدل ما ناخد صورة
# لرسالة خطأ ونقول إن التطبيق فتح.
ensure_app() {
  local tries=0
  while [ $tries -lt 24 ]; do
    F=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)
    echo "FOCUS> $F"
    case "$F" in
      *com.wared.app*) echo "APP-FOREGROUND> yes"; return 0 ;;
    esac
    adb shell input keyevent 4 >/dev/null 2>&1
    adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1
    tries=$((tries + 1))
    sleep 5
  done
  echo "APP-FOREGROUND> no"
  return 1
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
adb logcat -c >/dev/null 2>&1
adb shell am start -n $PKG/.MainActivity >/dev/null 2>&1
sleep 45
FG=0; ensure_app && FG=1
sleep 3
adb exec-out screencap -p > screenshots/io_02_new_after_upgrade.png 2>/dev/null
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1
echo "UI-TEXT> $(grep -o 'text="[^"]*"' /tmp/ui.xml 2>/dev/null | head -14 | tr '\n' ' ')"
SHOPUI=no; grep -q 'بقالة النور' /tmp/ui.xml 2>/dev/null && SHOPUI=yes
adb shell am force-stop $PKG >/dev/null 2>&1
sleep 2

echo "=== ٥) القاعدة بعد الترقية"
pull_db /tmp/io_after
python3 tools/check_old_db.py after /tmp/io_after/wared.db
DBRC=$?

echo "=== ٦) أخطاء قاعدة البيانات في اللوج (من بعد التحديث بس)"
DBEX=$(adb logcat -d 2>/dev/null | grep -c "DatabaseException")
echo "IO-AFTER-DBEXCEPTIONS> $DBEX"
adb logcat -d 2>/dev/null | grep "DatabaseException" | tail -3

echo "IO-AFTER-FOREGROUND> $FG"
echo "IO-AFTER-UI-SHOP> $SHOPUI"
if [ $DBRC -eq 0 ] && [ "$FG" = "1" ] && [ "$SHOPUI" = "yes" ] && [ "$DBEX" = "0" ]; then
  echo "INSTALL-OVER-VERDICT> PASS"
  echo "INSTALL-OVER-DONE"
  exit 0
fi
echo "INSTALL-OVER-VERDICT> FAIL"
echo "INSTALL-OVER-DONE"
exit 1
