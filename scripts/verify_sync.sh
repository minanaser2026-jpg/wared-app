#!/usr/bin/env bash
# بيتأكد من Firestore بعد ما الجهازين خلصوا: فاتورتين، جهازين مختلفين، ترقيم سليم.
set -e
API_KEY=$(python3 -c "import json;d=json.load(open('android/app/google-services.json'));print(d['client'][0]['api_key'][0]['current_key'])")
PROJECT=$(python3 -c "import json;d=json.load(open('android/app/google-services.json'));print(d['project_info']['project_id'])")
EMAIL=wared.sync.test@example.com
PASS='Wared-Sync-2026!'

AUTH=$(curl -s -X POST "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$API_KEY" \
  -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASS\",\"returnSecureToken\":true}")
SYNC_UID=$(echo "$AUTH" | jq -r '.localId // empty')
TOKEN=$(echo "$AUTH" | jq -r '.idToken // empty')
if [ -z "$SYNC_UID" ] || [ -z "$TOKEN" ]; then echo "AUTH FAILED: $AUTH"; exit 1; fi
echo "uid=$SYNC_UID"

DOCS=$(curl -s "https://firestore.googleapis.com/v1/projects/$PROJECT/databases/(default)/documents/stores/$SYNC_UID/sync_ops?pageSize=300" \
  -H "Authorization: Bearer $TOKEN")

echo "$DOCS" | jq -r '.documents[]? | [.fields.op_id.stringValue, .fields.kind.stringValue, .fields.tbl.stringValue, .fields.device_id.stringValue] | @tsv' | sort | head -40

INVOICE_OPS=$(echo "$DOCS" | jq '[.documents[]? | select(.fields.kind.stringValue=="op") | select(.fields.payload.mapValue.fields.handler.stringValue=="invoice.issue")] | length')
DEVICES=$(echo "$DOCS" | jq -r '[.documents[]? | select(.fields.kind.stringValue=="op") | select(.fields.payload.mapValue.fields.handler.stringValue=="invoice.issue") | .fields.device_id.stringValue] | unique | length')
OPIDS=$(echo "$DOCS" | jq -r '[.documents[]? | .fields.op_id.stringValue] | length')
UNIQ=$(echo "$DOCS" | jq -r '[.documents[]? | .fields.op_id.stringValue] | unique | length')

echo "invoice_ops=$INVOICE_OPS devices=$DEVICES ops=$OPIDS unique_op_ids=$UNIQ"
if [ "$INVOICE_OPS" -lt 2 ]; then echo "FAIL: متوقع فاتورتين على الأقل (واحدة من كل جهاز)"; exit 1; fi
if [ "$DEVICES" -ne 2 ]; then echo "FAIL: الفاتورتين لازم يكونوا من جهازين مختلفين"; exit 1; fi
if [ "$OPIDS" -ne "$UNIQ" ]; then echo "FAIL: فيه عمليات مكررة"; exit 1; fi
PER_DEVICE=$(echo "$DOCS" | jq -r '[.documents[]? | select(.fields.kind.stringValue=="op") | select(.fields.payload.mapValue.fields.handler.stringValue=="invoice.issue") | .fields.device_id.stringValue] | group_by(.) | map(length) | min')
if [ "$PER_DEVICE" -lt 1 ]; then echo "FAIL: فيه جهاز مالوش فاتورة"; exit 1; fi
echo "SYNC OK: $INVOICE_OPS فاتورة من $DEVICES أجهزة، بدون تكرار، لكل جهاز فاتورة على الأقل"
