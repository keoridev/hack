"""Rebuild the synthetic external acceptance pack from original XML contents.

The compressed recipe preserves every uncompressed OOXML entry, not the
original ZIP byte representation. Verify the aggregate digest derived from
the original attached 17 files before allowing any tests to execute.
Only Python's standard library is used; the app itself remains pure Dart.
"""
import base64
import hashlib
import json
from pathlib import Path
import sys
import zipfile
import zlib

EXPECTED = "a0aa777b6decada9d7f335aba03afd74b269ef67ff6ae3b9b0e2f2f090aea644"


def expand(blob):
    if isinstance(blob, str):
        return blob.encode("utf-8")
    templates = blob["templates"]
    rows = [
        templates[(n - 1) % len(templates)]
        .replace("@ROW@", str(n + 4))
        .replace("@N@", str(n))
        .replace("@ID@", str(900000 + n))
        for n in range(1, blob["n"] + 1)
    ]
    return (blob["prefix"] + "".join(rows) + blob["suffix"]).encode("utf-8")


def main():
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=False)
    recipe = json.loads(zlib.decompress(base64.b64decode(
        Path(__file__).with_name("external_excel_pack.b64").read_text()
    )))
    blobs = [expand(b) for b in recipe["blobs"]]
    for name, parts in recipe["files"]:
        with zipfile.ZipFile(target / name, "x", compression=zipfile.ZIP_DEFLATED) as book:
            for part, i in zip(recipe["parts"], parts, strict=True):
                book.writestr(part, blobs[i])
    (target / "17_corrupted.xlsx").write_bytes(recipe["corrupt"].encode("utf-8"))
    files = sorted(target.glob("*.xlsx"))
    if len(files) != 17:
        raise ValueError("expected 17 fixtures")
    h = hashlib.sha256()
    for f in files:
        h.update(f.name.encode() + b"\0")
        if f.name == "17_corrupted.xlsx":
            h.update(f.read_bytes())
        else:
            with zipfile.ZipFile(f) as book:
                for name in sorted(book.namelist()):
                    h.update(name.encode() + b"\0" + hashlib.sha256(book.read(name)).digest())
    if h.hexdigest() != EXPECTED:
        raise ValueError(f"source OOXML digest mismatch: {h.hexdigest()}")
    print(f"Original OOXML contents verified: {len(files)} files; SHA256={h.hexdigest()}")


if __name__ == "__main__":
    main()
