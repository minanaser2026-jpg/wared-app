#!/usr/bin/env python3
"""بناء فرق صغير بين نسختين من الـAPK وتطبيقه.

الطريقة: تقسيم الملفين لنفس القطع بنفس القاعدة (content-defined chunking) بدل
حدود ثابتة، فالقطع المتطابقة بتفضل متطابقة حتى لو الملف اتزحزح. الفرق بيبقى
قائمة عمليات: انسخ من القديم (إزاحة + طول) أو بايتات جديدة.

الاستخدام:
  mkpatch.py build old.apk new.apk patch.wrdp
  mkpatch.py apply old.apk patch.wrdp out.apk
"""
import hashlib
import struct
import sys

MAGIC = b"WRDP1"
MASK64 = (1 << 64) - 1


def _gear_table():
    # جدول ثابت (نفس القيم كل مرة) عشان أي أداة تقدر تبني أو تطبق
    tbl = []
    x = 0x9E3779B97F4A7C15
    for _ in range(256):
        x = (x * 6364136223846793005 + 1442695040888963407) & MASK64
        tbl.append(x)
    return tbl


GEAR = _gear_table()
MIN_CHUNK = 1024
MAX_CHUNK = 16384
AVG_MASK = (1 << 11) - 1  # متوسط ~٢ كيلوبايت


def chunks(data):
    start = 0
    h = 0
    for i, b in enumerate(data):
        h = ((h << 1) + GEAR[b]) & MASK64
        size = i - start + 1
        if size >= MIN_CHUNK and ((h & AVG_MASK) == 0 or size >= MAX_CHUNK):
            yield start, i + 1
            start = i + 1
            h = 0
    if start < len(data):
        yield start, len(data)


def build(old: bytes, new: bytes, out_path: str) -> tuple[int, int]:
    index = {}
    for s, e in chunks(old):
        index[hashlib.sha1(old[s:e]).digest()] = (s, e - s)

    ops = []
    lit_start = None
    copied = 0
    literal = 0
    for s, e in chunks(new):
        key = hashlib.sha1(new[s:e]).digest()
        hit = index.get(key)
        if hit is not None:
            if lit_start is not None:
                ops.append((1, new[lit_start:s]))
                literal += s - lit_start
                lit_start = None
            ops.append((0, hit))
            copied += e - s
        else:
            if lit_start is None:
                lit_start = s
    if lit_start is not None:
        ops.append((1, new[lit_start:]))
        literal += len(new) - lit_start

    with open(out_path, "wb") as f:
        f.write(MAGIC)
        for kind, payload in ops:
            if kind == 0:
                off, length = payload
                f.write(b"\x00")
                f.write(struct.pack(">II", off, length))
            else:
                f.write(b"\x01")
                f.write(struct.pack(">I", len(payload)))
                f.write(payload)
    return copied, literal


def apply(old_path: str, patch_path: str, out_path: str) -> bytes:
    old = open(old_path, "rb").read()
    patch = open(patch_path, "rb").read()
    if patch[:5] != MAGIC:
        raise SystemExit("bad magic")
    at = 5
    out = bytearray()
    while at < len(patch):
        op = patch[at]
        at += 1
        if op == 0:
            off, length = struct.unpack(">II", patch[at:at + 8])
            at += 8
            out += old[off:off + length]
        elif op == 1:
            (length,) = struct.unpack(">I", patch[at:at + 4])
            at += 4
            out += patch[at:at + length]
            at += length
        else:
            raise SystemExit("bad op")
    open(out_path, "wb").write(bytes(out))
    return bytes(out)


def main():
    if len(sys.argv) < 5:
        print(__doc__)
        raise SystemExit(2)
    cmd = sys.argv[1]
    if cmd == "build":
        old = open(sys.argv[2], "rb").read()
        new = open(sys.argv[3], "rb").read()
        copied, literal = build(old, new, sys.argv[4])
        print(f"patch={sys.argv[4]} copied={copied} literal={literal}")
    elif cmd == "apply":
        out = apply(sys.argv[2], sys.argv[3], sys.argv[4])
        print(f"applied bytes={len(out)} sha256={hashlib.sha256(out).hexdigest()}")
    else:
        raise SystemExit("unknown command")


if __name__ == "__main__":
    main()
