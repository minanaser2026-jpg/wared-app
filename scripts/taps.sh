#!/usr/bin/env bash
# فحص يدوي بإحداثيات ثابتة: كل ضغطة بتتصور، وأنا بقرا الصور بنفسي.
# TAPS="360,977;600,1180"  أو  TAPS="t:Nour" للكتابة في الحقل المحدد
# الاستخدام: taps.sh <apk> [package]
set +e
APK="$1"
PKG="${2:-com.wared.app}"
OUT="screenshots"
mkdir -p "$OUT"
N=0
snap() { N=$((N+1)); local name; name=$(printf '%02d_%s' "$N" "$1"); adb exec-out screencap -p > "$OUT/$name.png" 2>/dev/null; echo "SHOT $name $(stat -c%s "$OUT/$name.png" 2>/dev/null)"; }
sleep_for() { sleep "${STEP_SLEEP:-3}"; }

adb shell wm size 720x1280
adb shell wm density 320
adb shell settings put secure navigation_mode 0 || true
adb shell settings put system navigation_bar_buttons 1 || true
adb install -r -d "$APK" 2>&1 | tail -2
adb shell am force-stop "$PKG"
adb shell pm clear "$PKG" >/dev/null 2>&1 || true
launch_app() {
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 6
  local focus
  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 "mCurrentFocus" || true)
  echo "FOCUS> $focus"
  case "$focus" in
    *"$PKG"*) return 0 ;;
    *) adb shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$PKG" >/dev/null 2>&1; sleep 6
       adb shell dumpsys window 2>/dev/null | grep -m1 "mCurrentFocus" | sed 's/^/FOCUS2> /' ;;
  esac
}
launch_app
sleep 12
snap launch

IFS=';' read -ra STEPS <<< "${TAPS}"
for step in "${STEPS[@]}"; do
  step="$(echo "$step" | xargs)"
  [ -z "$step" ] && continue
  case "$step" in
    t:*) adb shell input text "${step#t:}"; sleep_for; snap "type" ;;
    s:*) adb shell input swipe "${step#s:}" | true; sleep_for; snap "swipe" ;;
    w:*) sleep "${step#w:}"; echo "WAIT ${step#w:}";;
    b:*) adb shell input keyevent 4; sleep_for; snap "back" ;;
    r:*) adb shell am force-stop "$PKG"; sleep 2; adb logcat -c >/dev/null 2>&1; launch_app; sleep "${step#r:}"; snap "restart"; adb logcat -d | grep -a "UPDATE>" | tail -25 ;;
    *) adb shell input tap "${step/,/ }"; sleep_for; snap "tap_${step/,/_}" ;;
  esac
done
snap final
echo "=== UPDATE LOG ==="
adb logcat -d | grep -a "UPDATE>" | tail -30
echo "=== DOWNLOADS ==="
adb shell ls -l "/sdcard/Download/WARED ONE/" 2>&1 | tail -10
ls -l "$OUT"
