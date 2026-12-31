#!/usr/bin/env python3
"""فحص قاعدة التطبيق قبل/بعد التحديث — قراءة فقط، وطبع سطور IO-* للمراجعة."""
import sqlite3, sys

stage, path = sys.argv[1], sys.argv[2]
con = sqlite3.connect(path)
cur = con.cursor()


def cols(table):
    try:
        return {r[1] for r in cur.execute(f'PRAGMA table_info({table})')}
    except Exception:
        return set()


def count(table):
    try:
        return cur.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]
    except Exception:
        return -1


version = cur.execute('PRAGMA user_version').fetchone()[0]
stores = cur.execute('SELECT name FROM stores LIMIT 1').fetchone()
store_name = stores[0] if stores else '(none)'
sync_cols = cols('sync_state')
audit_cols = cols('audit_log')
store_cols = cols('stores')

print(f'IO-{stage.upper()}-VERSION> {version}')
print(f'IO-{stage.upper()}-STORE> {store_name!r}')
print(f'IO-{stage.upper()}-COUNTS> stores={count("stores")} items={count("items")} '
      f'invoices={count("invoices")} customers={count("customers")} audit_log={count("audit_log")}')
print(f'IO-{stage.upper()}-HAS-PULLED> {"pulled_hlc" in sync_cols}')
print(f'IO-{stage.upper()}-HAS-AUDIT-UID> {"uid" in audit_cols}')
print(f'IO-{stage.upper()}-HAS-CLOUD-UID> {"cloud_uid" in store_cols}')

if stage == 'after':
    ok = (version >= 18
          and 'pulled_hlc' in sync_cols
          and 'uid' in audit_cols
          and 'cloud_uid' in store_cols
          and store_name == 'بقالة النور'
          and count('items') >= 2)
    print(f'IO-AFTER-VERDICT> {"PASS" if ok else "FAIL"}')
    sys.exit(0 if ok else 1)
con.close()
