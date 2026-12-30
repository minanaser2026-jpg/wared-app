#!/usr/bin/env python3
"""يبحث عن مستندات المحل التي ownerUid = حساب معين، ويعرض شجرة أي محل يخصه."""
import json, subprocess, sys, urllib.error, urllib.request

PROJECT = "wared-3be7d"
BASE = "https://firestore.googleapis.com/v1/projects/%s/databases/%%28default%%29/documents" % PROJECT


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


def main():
    uid = sys.argv[1]
    tok = token()
    st, d = req(BASE + "/stores/" + uid, tok)
    print("DIRECT_GET", st, json.dumps(d, ensure_ascii=False)[:300])
    q = {"structuredQuery": {"from": [{"collectionId": "stores"}],
                             "where": {"fieldFilter": {"field": {"fieldPath": "ownerUid"},
                                                       "op": "EQUAL",
                                                       "value": {"stringValue": uid}}},
                             "limit": 5}}
    st, d = req(BASE + ":runQuery", tok, "POST", q)
    print("QUERY_OWNER", st)
    if isinstance(d, list):
        for row in d:
            doc = row.get("document")
            if doc:
                print("  found", doc.get("name"), json.dumps(doc.get("fields", {}), ensure_ascii=False)[:300])
        if not any(r.get("document") for r in d):
            print("  no document with ownerUid =", uid)
    else:
        print(" ", json.dumps(d, ensure_ascii=False)[:300])
    # أي مستند عضوية بالـ uid ده في أي محل
    q2 = {"structuredQuery": {"from": [{"collectionId": "members", "allDescendants": True}],
                              "where": {"fieldFilter": {"field": {"fieldPath": "__name__"},
                                                        "op": "EQUAL",
                                                        "value": {"referenceValue": "%s/stores/__none__/members/%s" % (BASE, uid)}}},
                              "limit": 1}}
    st, d = req(BASE + ":runQuery", tok, "POST", q2)
    print("MEMBERS_ANY", st, json.dumps(d, ensure_ascii=False)[:200])


if __name__ == "__main__":
    main()
