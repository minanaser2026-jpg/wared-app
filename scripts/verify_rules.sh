#!/usr/bin/env bash
# يتأكد إن القواعد المنشورة فعلاً على Firestore هي نفس الملف اللي في المستودع.
set -e
P=wared-3be7d
T=$(gcloud auth print-access-token)
N=$(curl -s -H "Authorization: Bearer $T" "https://firebaserules.googleapis.com/v1/projects/$P/releases/cloud.firestore" | python3 -c "import json,sys;print(json.load(sys.stdin)['rulesetName'])")
echo "RELEASE-RULESET: $N"
curl -s -H "Authorization: Bearer $T" "https://firebaserules.googleapis.com/v1/$N" -o /tmp/rs.json
python3 - <<'PY'
import json, hashlib
d = json.load(open('/tmp/rs.json'))
c = d['source']['files'][0]['content']
open('/tmp/live.rules', 'w').write(c)
print('LIVE-SHA', hashlib.sha256(c.encode()).hexdigest())
print('LIVE-LINES', c.count('\n'))
PY
curl -sL https://raw.githubusercontent.com/minanaser2026-jpg/wared-app/main/firestore.rules -o /tmp/repo.rules
echo "REPO-SHA $(sha256sum /tmp/repo.rules | cut -d' ' -f1)"
if diff -q /tmp/live.rules /tmp/repo.rules >/dev/null; then echo RULES-MATCH; else echo RULES-DIFFER; diff /tmp/live.rules /tmp/repo.rules | head -20; fi
