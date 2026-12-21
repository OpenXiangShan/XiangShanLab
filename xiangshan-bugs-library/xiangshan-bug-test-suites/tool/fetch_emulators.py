#!/usr/bin/env python3
"""Download and verify emulator binaries attached to the GitHub Release."""

import argparse
import hashlib
import shutil
import sys
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path

DEFAULT_REPO = "OpenXiangShan/XiangShanLab"
DEFAULT_TAG = "bug-test-suites-34cases-emulators"
MANIFEST_COLUMNS = ["issue_path", "emulator_file", "asset_name", "sha256"]
CHUNK_SIZE = 1024 * 1024

ROOT = Path(__file__).resolve().parent.parent


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while True:
            chunk = handle.read(CHUNK_SIZE)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def load_manifest(path):
    rows = []
    with path.open("r", encoding="utf-8") as handle:
        header = handle.readline().rstrip("\n").split("\t")
        if header != MANIFEST_COLUMNS:
            raise ValueError(f"unexpected manifest header in {path}: {header}")
        for line_number, line in enumerate(handle, 2):
            line = line.rstrip("\n")
            if not line:
                continue
            parts = line.split("\t")
            if len(parts) != len(MANIFEST_COLUMNS):
                raise ValueError(f"{path}:{line_number}: expected {len(MANIFEST_COLUMNS)} columns")
            rows.append(dict(zip(MANIFEST_COLUMNS, parts)))
    return rows


def target_path(row):
    target = (ROOT / row["issue_path"] / "artifacts" / "emulator" / row["emulator_file"]).resolve()
    try:
        target.relative_to(ROOT)
    except ValueError as exc:
        raise ValueError(f"unsafe destination path in manifest: {row['issue_path']}") from exc
    return target


def download_and_verify(url, cache_path, expected_sha256):
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "xiangshan-bug-test-suites-fetch-emulators"},
    )
    with urllib.request.urlopen(request, timeout=120) as response, cache_path.open("wb") as output:
        shutil.copyfileobj(response, output, CHUNK_SIZE)
    actual = sha256_file(cache_path)
    if actual != expected_sha256:
        cache_path.unlink(missing_ok=True)
        raise RuntimeError(f"SHA256 mismatch for {cache_path.name}: expected {expected_sha256}, got {actual}")


def check_rows(rows):
    failures = 0
    for row in rows:
        target = target_path(row)
        relative = target.relative_to(ROOT)
        if not target.is_file():
            print(f"[missing] {relative}")
            failures += 1
            continue
        actual = sha256_file(target)
        if actual != row["sha256"]:
            print(f"[mismatch] {relative}: expected {row['sha256']}, got {actual}")
            failures += 1
        else:
            print(f"[ok] {relative}")
    if failures:
        print(f"{failures} of {len(rows)} emulator files failed verification")
        return 1
    print(f"All {len(rows)} emulator files verified")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default=DEFAULT_REPO, help=f"GitHub repository (default: {DEFAULT_REPO})")
    parser.add_argument("--tag", default=DEFAULT_TAG, help=f"Release tag (default: {DEFAULT_TAG})")
    parser.add_argument("--manifest", type=Path, default=ROOT / "manifest.tsv", help="Path to manifest.tsv")
    parser.add_argument("--check", action="store_true", help="Only verify local emulator files")
    parser.add_argument("--dry-run", action="store_true", help="Print the download plan without downloading")
    args = parser.parse_args()

    rows = load_manifest(args.manifest)

    if args.dry_run:
        for row in rows:
            print(f"{row['issue_path']} <- {row['asset_name']} ({row['sha256']})")
        return 0

    if args.check:
        return check_rows(rows)

    grouped = {}
    for row in rows:
        asset_name = row["asset_name"]
        if Path(asset_name).name != asset_name:
            raise ValueError(f"invalid asset name in manifest: {asset_name}")
        existing = grouped.setdefault(asset_name, [])
        existing.append(row)

    failures = 0
    with tempfile.TemporaryDirectory(prefix="xiangshan-emulators-") as temp_dir:
        temp_root = Path(temp_dir)
        for asset_name, asset_rows in grouped.items():
            expected_sha256 = asset_rows[0]["sha256"]
            if any(row["sha256"] != expected_sha256 for row in asset_rows):
                raise ValueError(f"conflicting SHA256 values for asset {asset_name}")

            targets = [(row, target_path(row)) for row in asset_rows]
            pending = []
            for row, target in targets:
                if target.is_file() and sha256_file(target) == row["sha256"]:
                    print(f"[skip] {target.relative_to(ROOT)}")
                else:
                    pending.append((row, target))
            if not pending:
                continue

            url = (
                f"https://github.com/{args.repo}/releases/download/"
                f"{urllib.parse.quote(args.tag, safe='')}/"
                f"{urllib.parse.quote(asset_name, safe='')}"
            )
            cache_path = temp_root / asset_name
            print(f"[download] {asset_name}")
            try:
                download_and_verify(url, cache_path, expected_sha256)
            except Exception as exc:
                print(f"[error] {asset_name}: {exc}", file=sys.stderr)
                failures += 1
                continue

            for row, target in pending:
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(cache_path, target)
                target.chmod(0o755)
                actual = sha256_file(target)
                if actual != row["sha256"]:
                    print(f"[error] {target.relative_to(ROOT)}: SHA256 mismatch after copy", file=sys.stderr)
                    failures += 1
                else:
                    print(f"[restored] {target.relative_to(ROOT)}")

    if failures:
        print(f"Completed with {failures} error(s)", file=sys.stderr)
        return 1
    print(f"Restored {len(rows)} emulator files from {len(grouped)} release assets")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
