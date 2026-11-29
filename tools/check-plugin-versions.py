#!/usr/bin/env python3
"""Fail when a published plugin payload changed since --base without a higher bundle version.

Compares the working tree, untracked files included, with the merge base of --base and HEAD.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path


def git(repo: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True)


def parse(version: str) -> tuple[int, ...]:
    return tuple(int(part) for part in version.split("."))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--base", required=True, help="git ref holding the published versions")
    args = parser.parse_args()
    found = git(args.repo, "merge-base", args.base, "HEAD")
    if found.returncode:
        print(f"no merge base with {args.base}: {found.stderr.strip()}", file=sys.stderr)
        return 2
    base = found.stdout.strip()
    bundles = [b for b in sorted((args.repo / "plugin-bundles").glob("*.json")) if b.name != "schema.json"]
    if not bundles:
        print("no plugin bundles found", file=sys.stderr)
        return 2
    changed, errors = 0, []
    for bundle in bundles:
        payload = f"plugins/{bundle.stem}"
        diff = git(args.repo, "diff", "--name-only", base, "--", payload)
        untracked = git(args.repo, "ls-files", "--others", "--exclude-standard", "--", payload)
        if diff.returncode or untracked.returncode:
            print(f"git failed on {payload}: {diff.stderr}{untracked.stderr}", file=sys.stderr)
            return 2
        if not diff.stdout and not untracked.stdout:
            continue
        previous = git(args.repo, "show", f"{base}:plugin-bundles/{bundle.name}")
        if previous.returncode:
            continue  # new bundle: nothing published to compare with
        changed += 1
        before = json.loads(previous.stdout)["version"]
        after = json.loads(bundle.read_text(encoding="utf-8"))["version"]
        if parse(after) <= parse(before):
            errors.append(f"{payload} changed but version went {before} -> {after}")
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    print(f"compared with {base[:7]}: {len(bundles)} bundles, {changed} changed, {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
