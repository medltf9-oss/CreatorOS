"""Generate and verify the backend payload integrity manifest.

Every file under the packaged backend is hashed into a manifest that is packed inside app.asar.
Electron fuses + ASAR integrity protect that manifest; this manifest protects the unpacked Python
backend, which Electron cannot hash. The manifest is generated from the exact directory that is
about to be copied to resources/backend, so it cannot describe a different payload by accident.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

SCHEMA = "creatoros.backend-integrity.v1"
ALGORITHM = "sha256"


def iter_files(root: Path):
    for path in sorted(root.rglob("*")):
        if path.is_symlink() or not path.is_file():
            continue
        relative = path.relative_to(root)
        if "__pycache__" in relative.parts or path.suffix == ".pyc":
            continue
        yield path, relative.as_posix()


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def build(root: Path) -> dict:
    files: dict[str, str] = {}
    tree = hashlib.sha256()
    for path, relative in iter_files(root):
        digest = sha256(path)
        files[relative] = digest
        tree.update(relative.encode("utf-8"))
        tree.update(b"\0")
        tree.update(digest.encode("ascii"))
        tree.update(b"\n")
    return {
        "schema": SCHEMA,
        "algorithm": ALGORITHM,
        "file_count": len(files),
        "tree_sha256": tree.hexdigest(),
        "files": files,
    }


def load(path: Path) -> dict:
    value = json.loads(path.read_text(encoding="utf-8"))
    if value.get("schema") != SCHEMA or value.get("algorithm") != ALGORITHM:
        raise ValueError("unsupported integrity manifest schema")
    files = value.get("files")
    if not isinstance(files, dict) or not files:
        raise ValueError("integrity manifest has no files")
    return value


def verify(root: Path, manifest_path: Path) -> int:
    manifest = load(manifest_path)
    expected: dict[str, str] = manifest["files"]
    actual = build(root)
    missing = sorted(set(expected) - set(actual["files"]))
    extra = sorted(set(actual["files"]) - set(expected))
    changed = sorted(
        path for path in set(expected) & set(actual["files"]) if expected[path] != actual["files"][path]
    )
    tree_match = manifest.get("tree_sha256") == actual["tree_sha256"]
    count_match = manifest.get("file_count") == actual["file_count"]
    if missing or extra or changed or not tree_match or not count_match:
        print("backend integrity mismatch", file=sys.stderr)
        for label, values in (("missing", missing), ("extra", extra), ("changed", changed)):
            for value in values:
                print(f"  {label}: {value}", file=sys.stderr)
        if not count_match:
            print(f"  file count: {manifest.get("file_count")} -> {actual["file_count"]}", file=sys.stderr)
        if not tree_match:
            print(f"  tree: {manifest.get("tree_sha256")} -> {actual["tree_sha256"]}", file=sys.stderr)
        return 1
    print(f"backend integrity verified ({actual["file_count"]} files)")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--payload", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)
    payload = args.payload.resolve()
    output = args.output.resolve()
    if not payload.is_dir():
        print(f"payload not found: {payload}", file=sys.stderr)
        return 1
    if args.check:
        if not output.is_file():
            print(f"integrity manifest not found: {output}", file=sys.stderr)
            return 1
        return verify(payload, output)
    manifest = build(payload)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {output} ({manifest["file_count"]} files)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
