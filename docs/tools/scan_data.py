#!/usr/bin/env python3
"""يقرأ من السحابة مين المحل اللي فيه بيانات فعلية: استعلام مجموعة على مستوى المشروع
لكل مجموعة، وبيطبع مسار كل مستند (وبالتالي صاحب المحل). قراءة فقط، مفيش أي كتابة."""
import json, subprocess, urllib.error, urllib.parse, urllib.request

PROJECT = "wared-3be7d"
BASE = "https://firestore.googleapis.com/v1/projects/%s/databases/%%28default%%29/documents" % PROJECT
COLS = ["invoices", "invoice_lines", "items", "customers", "sync_ops"]


def token():
    return subprocess.check_output(["gcloud", "auth", "print-access-token"]).decode().strip()


def req(url, tok, method="GET", body=None):
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.Request(url, data=data, method=method,
                               headers={"Authorization": "Bearer " + tok,
                                        "x-goog-user-project": PROJECT,
                                        "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(r) as resp:
            return resp.status, json.loads(resp.read().decode())
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw[:300]}


def val(fields, k):
    v = (fields or {}).get(k) or {}
    for t, x in v.items():
        return x
    return None


def main():
    tok = token()
    users, page = {}, None
    while True:
        url = "https://identitytoolkit.googleapis.com/v1/projects/%s/accounts:batchGet?maxResults=1000" % PROJECT
        if page:
            url += "&nextPageToken=" + urllib.parse.quote(page)
        st, d = req(url, tok)
        if st != 200:
            print("USERS_FAIL", st); break
        for u in d.get("users", []):
            users[u.get("localId")] = u.get("email", "")
        page = d.get("nextPageToken")
        if not page:
            break
    print("USERS", len(users), flush=True)

    owners = {}
    for c in COLS:
        body = {"structuredQuery": {"from": [{"collectionId": c, "allDescendants": True}], "limit": 5}}
        st, d = req(BASE + ":runQuery", tok, "POST", body)
        if st != 200:
            print("CG_FAIL", c, st, json.dumps(d)[:200], flush=True)
            continue
        found = []
        for row in (d if isinstance(d, list) else []):
            doc = row.get("document")
            if not doc:
                continue
            path = doc["name"].split("/documents/")[-1]
            parts = path.split("/")
            owner = parts[1] if len(parts) > 1 and parts[0] == "stores" else "?"
            found.append((path, owner))
        print("CG", c, "docs:", len(found), flush=True)
        for path, owner in found:
            owners.setdefault(owner, set()).add(c)
            print("  DOC", path, "| owner:", owner, "| email:", users.get(owner, "?"), flush=True)

    print("OWNERS_WITH_DATA", len(owners), flush=True)
    for owner, cols in owners.items():
        print("OWNER", owner, "| email:", users.get(owner, "?"), "| cols:", sorted(cols), flush=True)


if __name__ == "__main__":
    main()
