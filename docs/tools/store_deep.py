#!/usr/bin/env python3
"""فحص عميق لشجرة محل واحد: المجموعات وعدد المستندات وحقول أول مستند. قراءة فقط."""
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


def fields(doc):
    out = {}
    for k, v in (doc.get("fields") or {}).items():
        for t, val in v.items():
            out[k] = (t, str(val)[:60])
    return out


def main():
    uid = sys.argv[1]
    tok = token()
    st, d = req(BASE + "/stores/" + uid, tok)
    print("STORE", st)
    if st == 200:
        for k, v in fields(d).items():
            print("  field", k, "=", v)
    st, d = req(BASE + "/stores/" + uid + ":listCollectionIds", tok, "POST", {"pageSize": 50})
    cols = d.get("collectionIds", []) if st == 200 else []
    print("COLLECTIONS", st, cols)
    for c in cols:
        st2, d2 = req(BASE + "/stores/%s/%s?pageSize=5" % (uid, c), tok)
        docs = d2.get("documents", []) if st2 == 200 else []
        print("--", c, "status", st2, "docs_in_page", len(docs))
        for doc in docs[:2]:
            print("   id", doc.get("name", "").split("/")[-1], json.dumps(fields(doc), ensure_ascii=False)[:300])
    # manifest داخل _snapshots
    st3, d3 = req(BASE + "/stores/%s/_snapshots/manifest" % uid, tok)
    print("MANIFEST", st3, json.dumps(fields(d3), ensure_ascii=False)[:400] if st3 == 200 else json.dumps(d3, ensure_ascii=False)[:200])


if __name__ == "__main__":
    main()
