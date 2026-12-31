#!/usr/bin/env bash
# ينشئ حساب خدمة لمشروع wared-3be7d، يديله صلاحية Firebase Auth، يعمل مفتاح،
# وبعدين يحط المفتاح في أسرار دالة Supabase — من غير ما يطبع أي سر على الشاشة.
# الاستخدام:  SB_TOKEN=... SUPABASE_REF=... bash scripts/wared_sa_setup.sh
set -euo pipefail
PROJECT=wared-3be7d
SA=wared-email-fn
SA_EMAIL="$SA@$PROJECT.iam.gserviceaccount.com"
REF="${SUPABASE_REF:-lfirfgexmtahcevcyfpe}"

echo "== service account"
gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT" >/dev/null 2>&1 || \
  gcloud iam service-accounts create "$SA" --project="$PROJECT" --display-name="wared email function"

echo "== roles"
for role in roles/firebaseauth.admin roles/firebase.sdkAdminServiceAgent; do
  gcloud projects add-iam-policy-binding "$PROJECT" \
    --member="serviceAccount:$SA_EMAIL" --role="$role" --condition=None >/dev/null 2>&1 || \
    echo "role skipped: $role"
done

echo "== key"
rm -f /tmp/wared-sa.json
gcloud iam service-accounts keys create /tmp/wared-sa.json --project="$PROJECT" --iam-account="$SA_EMAIL" >/dev/null
python3 - <<'PY'
import json,os,urllib.request,urllib.error
tok=os.environ['SB_TOKEN']; ref=os.environ.get('SUPABASE_REF','lfirfgexmtahcevcyfpe')
sa=open('/tmp/wared-sa.json').read()
secrets=[{"name":"FIREBASE_SA","value":sa}]
req=urllib.request.Request(f'https://api.supabase.com/v1/projects/{ref}/secrets',
    data=json.dumps(secrets).encode(),method='POST',
    headers={'Authorization':f'Bearer {tok}','Content-Type':'application/json'})
try:
    with urllib.request.urlopen(req) as r:
        print('FIREBASE_SA set, http', r.status)
except urllib.error.HTTPError as e:
    print('FIREBASE_SA failed', e.code, e.read().decode()[:200])
# تأكيد: بنقرا أسماء الأسرار بس
req2=urllib.request.Request(f'https://api.supabase.com/v1/projects/{ref}/secrets',
    headers={'Authorization':f'Bearer {tok}'})
with urllib.request.urlopen(req2) as r:
    names=[s.get('name') for s in json.loads(r.read().decode())]
print('SECRETS:', ','.join(names))
PY
rm -f /tmp/wared-sa.json
echo "== done (key deleted from disk)"
