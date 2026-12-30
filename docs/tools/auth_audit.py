#!/usr/bin/env python3
"""جرد حسابات فايربيز وبيانات المحل — للقراءة فقط، بدون أي تعديل.

التشغيل من Cloud Shell المسجل عليه مشروع wared-3be7d:
    python3 docs/tools/auth_audit.py
    python3 docs/tools/auth_audit.py --uid <UID>   # فحص حساب محدد
"""
import json, subprocess, sys, urllib.error, urllib.parse, urllib.request

PROJECT = "wared-3be7d"
HDRS = lambda tok: {"Authorization": "Bearer " + tok, "x-goog-user-project": PROJECT}
FS = "https://firestore.googleapis.com/v1/projects/%s/databases/%%28default%%29/documents" % PROJECT


def token():
    return subprocess.check_output(["gcloud", "auth", "print-access-token"]).decode().strip()


def get(url, tok):
    req = urllib.request.Request(url, headers=HDRS(tok))
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        body = e.read().decode()
        try:
            return e.code, json.loads(body)
        except Exception:
            return e.code, {"raw": body[:400]}


def list_users(tok):
    users, page = [], None
    while True:
        url = ("https://identitytoolkit.googleapis.com/v1/projects/%s/accounts:batchGet?maxResults=1000" % PROJECT)
        if page:
            url += "&nextPageToken=" + urllib.parse.quote(page)
        st, d = get(url, tok)
        if st != 200:
            print("USERS FAIL", st, json.dumps(d, ensure_ascii=False)[:400]); return users
        users += d.get("users", [])
        page = d.get("nextPageToken")
        if not page:
            return users


def main():
    tok = token()
    uid_arg = None
    if "--uid" in sys.argv:
        uid_arg = sys.argv[sys.argv.index("--uid") + 1]

    users = list_users(tok)
    rows = []
    for u in users:
        email = u.get("email", "")
        if email.endswith("@waredproof.com"):
            continue
        rows.append((int(u.get("createdAt", 0)), u.get("localId"), email,
                     u.get("metadata", {}).get("lastSignInAt")))
    rows.sort(reverse=True)
    print("TOTAL_USERS", len(users), "| NON_PROBE", len(rows))
    for c, uid, email, last in rows[:8]:
        print("USER", uid, email, "created_ms", c, "last_signin", last)

    uid = uid_arg or (rows[0][1] if rows else None)
    if not uid:
        print("NO_ACCOUNT"); return
    print("CHOSEN", uid)

    st, d = get(FS + "/stores/" + uid, tok)
    print("STORE_DOC", st, json.dumps(d, ensure_ascii=False)[:900])
    st, d = get(FS + "/stores/" + uid + "/members/" + uid, tok)
    print("MEMBER_DOC", st, json.dumps(d, ensure_ascii=False)[:600])
    st, d = get(FS + "/stores?pageSize=8", tok)
    ids = [x.get("name", "").split("/documents/")[-1] for x in d.get("documents", [])] if st == 200 else []
    print("STORES_LIST", st, ids, json.dumps(d, ensure_ascii=False)[:300] if st != 200 else "")


if __name__ == "__main__":
    main()
