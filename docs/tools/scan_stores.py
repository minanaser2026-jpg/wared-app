#!/usr/bin/env python3
"""يقرأ كل مستندات المحلات ويطبع اسم المحل وعدّ ما فيه وصاحبه وبريده. قراءة فقط."""
import json, subprocess, urllib.error, urllib.parse, urllib.request

PROJECT = "wared-3be7d"
BASE = "https://firestore.googleapis.com/v1/projects/%s/databases/%%28default%%29/documents" % PROJECT
COLS = ["sync_ops", "invoices", "items", "customers", "invoice_lines"]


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
            return e.code, {"raw": raw[:200]}


def val(fields, k):
    v = (fields or {}).get(k) or {}
    for t, x in v.items():
        return x
    return None


def main():
    tok = token()
    users = {}
    page = None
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
    print("USERS", len(users))

    stores, page = [], None
    while True:
        url = BASE + "/stores?pageSize=300"
        if page:
            url += "&pageToken=" + urllib.parse.quote(page)
        st, d = req(url, tok)
        if st != 200:
            print("STORES_FAIL", st, json.dumps(d)[:200]); break
        stores += d.get("documents", [])
        page = d.get("nextPageToken")
        if not page:
            break
    print("STORES", len(stores))

    rows = []
    for s in stores:
        f = s.get("fields", {})
        name = val(f, "name") or ""
        owner = val(f, "ownerUid") or ""
        created = val(f, "created_at") or ""
        path = s["name"].split("/documents/")[-1]
        counts = {}
        total = 0
        for c in COLS:
            q = {"structuredQuery": {"from": [{"collectionId": c, "allDescendants": True}],
                                     "where": {"fieldFilter": {"field": {"fieldPath": "__name__"},
                                                               "op": "GREATER_THAN_OR_EQUAL",
                                                               "value": {"referenceValue": "%s/%s/%s" % (BASE, path, c)}}}},
                 "aggregates": [{"alias": "n", "count": {}}]}
            st2, d2 = req(BASE + ":runAggregationQuery", tok, "POST", q)
            n = 0
            if isinstance(d2, list) and d2:
                n = int(float(d2[0].get("result", {}).get("aggregateFields", {}).get("n", {}).get("integerValue", 0)))
            counts[c] = n
            total += n
        rows.append((total, path, name, owner, created, counts))
    rows.sort(reverse=True)
    for total, path, name, owner, created, counts in rows[:12]:
        print("STORE", path, "| name:", repr(name), "| owner:", owner, "| email:", users.get(owner, "?"),
              "| created:", created, "| total:", total, counts)


if __name__ == "__main__":
    main()
