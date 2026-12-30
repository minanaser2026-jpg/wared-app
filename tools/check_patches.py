#!/usr/bin/env python3
"""حارس وقت النشر: مفيش فرق يتنشر من غير بصمة الملف اللي بيتطبق عليه.

التطبيق بيقارن بصمة الملف المثبت بـfrom_sha256 قبل ما يطبّق أي فرق. لو الفرق
اتنشر من غيرها، التطبيق بيروح على النسخة الكاملة — لكن الأفضل إن البناء نفسه
يفشل بدل ما ننشر ملف ناقص.
"""
import json
import sys

path = sys.argv[1] if len(sys.argv) > 1 else "docs/update-staged.json"
d = json.load(open(path, encoding="utf-8"))
bad = [f"{v}:{a}"
       for v, variants in (d.get("patches") or {}).items()
       for a, e in variants.items()
       if not e.get("from_sha256")]
if bad:
    print("PATCH-WITHOUT-FROM-SHA256", ", ".join(bad))
    raise SystemExit(1)
total = sum(len(v) for v in (d.get("patches") or {}).values())
print("PATCHES-OK", total)
