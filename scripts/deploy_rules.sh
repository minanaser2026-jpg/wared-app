#!/usr/bin/env bash
# نشر قواعد Firestore عبر Firebase Rules REST API — من Cloud Shell مباشرة.
set -e
P=wared-3be7d
TOKEN=$(gcloud auth print-access-token)
curl -sL https://raw.githubusercontent.com/minanaser2026-jpg/wared-app/main/firestore.rules -o /tmp/r.rules
echo "RULES-LINES: $(wc -l < /tmp/r.rules)"
BODY=$(python3 -c "import json;print(json.dumps({'source':{'files':[{'name':'firestore.rules','content':open('/tmp/r.rules').read()}]}}))")
RS=$(curl -s -X POST "https://firebaserules.googleapis.com/v1/projects/$P/rulesets" -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d "$BODY")
NAME=$(echo "$RS" | python3 -c "import sys,json;print(json.load(sys.stdin).get('name',''))")
echo "RULESET: $NAME"
if [ -z "$NAME" ]; then echo "RULESET-FAILED"; echo "$RS" | head -c 500; exit 1; fi
curl -s -X PATCH "https://firebaserules.googleapis.com/v1/projects/$P/releases/cloud.firestore" -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d "{\"release\":{\"name\":\"projects/$P/releases/cloud.firestore\",\"rulesetName\":\"$NAME\"}}" | head -c 400
echo
echo "DEPLOY-DONE"
