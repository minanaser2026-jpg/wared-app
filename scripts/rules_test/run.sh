#!/usr/bin/env bash
# اختبار قواعد Firestore على المحاكي: الكاشير بصلاحيات مقفولة، والمفاتيح، وسجل التعديلات.
# الاستخدام: bash scripts/rules_test/run.sh   (محتاج npx + java)
set -e
cd "$(dirname "$0")"
cp ../../firestore.rules ./firestore.rules
npx -y firebase-tools@13.29.0 emulators:exec --only firestore --project wared-rules-test "node rest_test.mjs"
