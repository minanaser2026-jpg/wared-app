#!/usr/bin/env python3
"""فحص قاعدة التطبيق قبل/بعد التحديث — قراءة فقط، وطبع سطور IO-* للمراجعة.

مش بيرمي استثناء لو جدول أو عمود ناقص: بيطبع (missing) ويفشل بترتيب،
عشان اللوج يقول السبب بدل traceback.
"""
import os
import sqlite3
import sys

stage, path = sys.argv[1], sys.argv[2]
S = stage.upper()

if not os.path.exists(path):
    print(f'IO-{S}-MISSING> {path}')
    sys.exit(1)

con = sqlite3.connect(path)  # نسخة على /tmp، مش الجهاز
cur = con.cursor()


def tables():
    try:
        return {r[0] for r in cur.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    except Exception:
        return set()


def cols(table):
    if table not in tables():
        return set()
    try:
        return {r[1] for r in cur.execute(f'PRAGMA table_info({table})')}
    except Exception:
        return set()


def count(table):
    if table not in tables():
        return -1
    try:
        return cur.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]
    except Exception:
        return -1


def one(sql):
    try:
        return cur.execute(sql).fetchone()
    except Exception:
        return None


version = one('PRAGMA user_version')[0]
store_row = one('SELECT name FROM stores ORDER BY id LIMIT 1') if 'stores' in tables() else None
store_name = store_row[0] if store_row else '(none)'
sync_cols, audit_cols, store_cols = cols('sync_state'), cols('audit_log'), cols('stores')

print(f'IO-{S}-TABLES> {len(tables())} tables')
print(f'IO-{S}-VERSION> {version}')
print(f'IO-{S}-STORE> {store_name}')
print(f'IO-{S}-COUNTS> stores={count("stores")} items={count("items")} '
      f'invoices={count("invoices")} customers={count("customers")} audit_log={count("audit_log")}')
print(f'IO-{S}-HAS-PULLED> {"pulled_hlc" in sync_cols}')
print(f'IO-{S}-HAS-AUDIT-UID> {"uid" in audit_cols}')
print(f'IO-{S}-HAS-CLOUD-UID> {"cloud_uid" in store_cols}')

if stage == 'after':
    checks = {
        'version>=18': version >= 18,
        'pulled_hlc': 'pulled_hlc' in sync_cols,
        'audit_log.uid': 'uid' in audit_cols,
        'stores.cloud_uid': 'cloud_uid' in store_cols,
        'store-name-kept': store_name == 'بقالة النور',
        'items-kept': count('items') >= 2,
    }
    for k, v in checks.items():
        print(f'IO-AFTER-CHECK> {k}={"ok" if v else "FAIL"}')
    ok = all(checks.values())
    print(f'IO-AFTER-VERDICT> {"PASS" if ok else "FAIL"}')
    con.close()
    sys.exit(0 if ok else 1)
con.close()
