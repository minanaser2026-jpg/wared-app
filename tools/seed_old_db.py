#!/usr/bin/env python3
"""بيحط بيانات حقيقية في قاعدة النسخة القديمة: محل باسمه، أصناف، عميل.

بيشتغل على أي شكل قديم للقاعدة: بيستخدم الأعمدة اللي موجودة فعلاً بس،
وبيعمل صف المحل لو مش موجود.
"""
import sqlite3
import sys

path = sys.argv[1]
con = sqlite3.connect(path)
cur = con.cursor()
now = '2026-12-01T10:00:00.000'


def cols(table):
    return {r[1]: r for r in cur.execute(f'PRAGMA table_info({table})')}


def insert(table, values):
    """بيدخل الصف بالأعمدة اللي موجودة بس، وبيكمّل أي عمود NOT NULL مالوش default."""
    have = cols(table)
    if not have:
        print(f'SEED-SKIP> no table {table}')
        return
    row = {k: v for k, v in values.items() if k in have}
    for name, info in have.items():
        if name in row:
            continue
        notnull, default, pk = info[3], info[4], info[5]
        if pk:
            continue
        if notnull and default is None:
            row[name] = 0 if info[2].upper() in ('INTEGER', 'REAL') else ''
    keys = ','.join(row)
    marks = ','.join('?' * len(row))
    cur.execute(f'INSERT INTO {table}({keys}) VALUES({marks})', list(row.values()))


store_cols = cols('stores')
if not store_cols:
    print('SEED-FAIL> no stores table')
    sys.exit(1)
existing = cur.execute('SELECT COUNT(*) FROM stores').fetchone()[0]
if existing:
    cur.execute("UPDATE stores SET name = ?" + (", country = 'eg'" if 'country' in store_cols else ''),
                ('بقالة النور',))
else:
    insert('stores', {'id': 1, 'name': 'بقالة النور', 'country': 'eg'})

for name, price in (('أرز', 2500), ('سكر', 1800)):
    insert('items', {'store_id': 1, 'name': name, 'sell_price': price,
                     'buy_price': price - 500, 'stock': 10, 'created_at': now})
insert('customers', {'store_id': 1, 'name': 'أحمد', 'created_at': now})
con.commit()

print(f'SEED-OK> stores={cur.execute("SELECT COUNT(*) FROM stores").fetchone()[0]} '
      f'items={cur.execute("SELECT COUNT(*) FROM items").fetchone()[0]} '
      f'customers={cur.execute("SELECT COUNT(*) FROM customers").fetchone()[0]}')
con.close()
