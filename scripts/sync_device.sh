#!/usr/bin/env bash
# جهاز واحد: يعمل فاتورة offline ويزامنها على Firestore.
set +e
L="$1"
adb wait-for-device
timeout 180 bash -c 'until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ]; do sleep 5; done'
adb devices
flutter devices
set -o pipefail
timeout 14m flutter test integration_test/sync_device_test.dart -d emulator-5554 \
  --dart-define=SYNC_EMAIL=wared.sync.test@example.com \
  --dart-define=SYNC_PASSWORD='Wared-Sync-2026!' \
  --dart-define=DEVICE_LETTER="$L" 2>&1 | tee "sync-$L.log"
RC=${PIPESTATUS[0]}
echo "SYNC exit=$RC"
grep -E "SYNC>|SYNC-DONE>|All tests passed|failed" "sync-$L.log" | tail -20
exit $RC
