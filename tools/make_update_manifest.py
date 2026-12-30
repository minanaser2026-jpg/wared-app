#!/usr/bin/env python3
"""كتابة ملف الإصدارات (docs/update.json) من ملفات الـAPK والفرق.

  make_update_manifest.py --version 1.0.2 --build 24 --tag v1.0.2-24 \
      --repo owner/repo --old-build 23 --out docs/update.json \
      --apk arm64=/path/wared-1.0.2-24-arm64.apk \
      --apk armv7=/path/wared-1.0.2-24-armv7.apk \
      --apk x86_64=/path/wared-1.0.2-24-x86_64.apk \
      --patch 1.0.1:arm64=/path/patch-arm64.wrdp \
      --patch 23:x86_64=/path/patch-x86_64.wrdp
"""
import argparse
import hashlib
import json
import os


def info(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return {"size": os.path.getsize(path), "sha256": h.hexdigest()}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", required=True)
    ap.add_argument("--build", required=True, type=int)
    ap.add_argument("--tag", required=True)
    ap.add_argument("--repo", required=True)
    ap.add_argument("--old-build", type=int)
    ap.add_argument("--out", required=True)
    ap.add_argument("--apk", action="append", default=[])
    ap.add_argument("--patch", action="append", default=[])
    ap.add_argument("--old-apk", action="append", default=[],
                    help="old_version:abi=/path/to/old.apk — مصدر كل فرق (إجباري)")
    ap.add_argument("--note", action="append", default=[])
    a = ap.parse_args()

    base = f"https://github.com/{a.repo}/releases/download/{a.tag}"
    apks = {}
    for item in a.apk:
        abi, path = item.split("=", 1)
        name = f"wared-{a.version}-{a.build}-{abi}.apk"
        d = info(path)
        apks[abi] = {"url": f"{base}/{name}", "sha256": d["sha256"], "size": d["size"]}

    # بصمة الملف الأصلي: التطبيق بيقارنها بالملف المثبت قبل ما يطبّق أي فرق.
    # من غيرها الفرق ممكن يتطبق على نسخة مش نسخته ويدّي ملف تالف.
    old_sha = {}
    for item in a.old_apk:
        key, path = item.split("=", 1)
        if not os.path.exists(path):
            raise SystemExit(f"OLD-APK-MISSING {path}")
        old_sha[key] = info(path)["sha256"]

    patches = {}
    for item in a.patch:
        key, path = item.split("=", 1)
        old_version, abi = key.split(":", 1)
        name = f"wared-{old_version}-{a.version}-{abi}.wrdp"
        src = old_sha.get(f"{old_version}:{abi}")
        if not src:
            raise SystemExit(f"PATCH-WITHOUT-SOURCE {old_version}:{abi}")
        d = info(path)
        patches.setdefault(old_version, {})[abi] = {
            "url": f"{base}/{name}",
            "sha256": d["sha256"],
            "size": d["size"],
            "from_sha256": src,
        }

    out = {"version": a.version, "build": a.build, "notes": a.note, "apks": apks, "patches": patches}
    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(json.dumps(out, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
