#!/usr/bin/env python3
"""بيحط بيانات حقيقية في قاعدة النسخة القديمة: محل باسمه، أصناف، عميل، فاتورة."""
import sqlite3, sys

path = sys.argv[1]
con = sqlite3.connect(path)
cur = con.cursor()
cur.execute("UPDATE stores SET name = 'بقالة النور', country = 'eg'")
now = '2026-12-01T10:00:00.000'
for name, price in (('أرز', 2500), ('سكر', 1800)):
    cur.execute(
        'INSERT INTO items(name, sell_price, buy_price, stock, created_at) VALUES(?,?,?,?,?)',
        (name, price, price - 500, 10, now))
cur.execute('INSERT INTO customers(name, created_at) VALUES(?,?)', ('أحمد', now))
con.commit()
con.close()
print('SEED-OK')
