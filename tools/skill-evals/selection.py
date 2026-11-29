#!/usr/bin/env python3
"""Prepare and score a manual skill-selection comparison. See README.md; not a CI check."""
from __future__ import annotations

import argparse
import json
import random
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
CASES = json.loads((HERE / "selection-cases.json").read_text(encoding="utf-8"))
SKILLS = ".agents/skills"


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(REPO), *args], capture_output=True, text=True, check=True).stdout


def catalog(ref: str) -> dict[str, str]:
    """Tracked skills at a git ref, or the working tree for WORK."""
    listed = git("ls-files", "-co", "--exclude-standard", SKILLS) if ref == "WORK" else \
        git("ls-tree", "-r", "--name-only", ref, SKILLS)
    out = {}
    for path in listed.splitlines():
        if not re.fullmatch(rf"{re.escape(SKILLS)}/[^/]+/SKILL\.md", path):
            continue
        text = (REPO / path).read_text(encoding="utf-8") if ref == "WORK" else git("show", f"{ref}:{path}")
        raw = re.search(r"^description:\s*(.*)$", text, re.M)[1].strip()
        if raw[:1] == '"':
            raw = raw[1:-1].replace('\\"', '"')
        elif raw[:1] == "'":
            raw = raw[1:-1].replace("''", "'")
        out[path.split("/")[2]] = raw
    return out


def prepare(args: argparse.Namespace) -> None:
    arms = {"old": catalog(args.old), "new": catalog(args.new)}
    unknown = [n for n in args.changed if n not in arms["new"]]
    expected = {c["expect"] for c in CASES} - {"NONE"}
    missing = expected - set(arms["old"]) | expected - set(arms["new"])
    if unknown or missing:
        sys.exit(f"not in both catalogs: {sorted(set(unknown) | missing)}")
    arms["broken"] = arms["new"] | {n: "Helps improve the quality of a game project." for n in args.changed}
    # Same skill ids and request order for a seed in every arm; arm hidden behind a run number.
    runs = [(a, s) for a in ("old", "new") for s in range(args.reps)] + [("broken", 0)]
    random.Random(args.reps).shuffle(runs)
    args.out.mkdir(parents=True)
    key = {}
    for number, (arm, seed) in enumerate(runs, 1):
        rng = random.Random(seed)
        names = sorted(arms["old"].keys() | arms["new"].keys())
        rng.shuffle(names)
        ids = {name: f"S{i:02d}" for i, name in enumerate(names, 1)}
        order = list(range(len(CASES)))
        rng.shuffle(order)
        lines = ["# Catalog"]
        for name, sid in ids.items():
            if name in arms[arm]:
                text = arms[arm][name]
                for other in sorted(ids, key=len, reverse=True):
                    text = text.replace(other, ids[other])
                lines.append(f"{sid}: {text}")
        lines.append("# Requests")
        lines += [f"R{i:02d}: {CASES[c]['request']}" for i, c in enumerate(order, 1)]
        run = args.out / f"run{number}"
        run.mkdir()
        (run / "task.md").write_text("\n\n".join(lines) + "\n", encoding="utf-8")
        key[number] = {"arm": arm, "ids": {v: k for k, v in ids.items()}, "order": order}
    args.key.write_text(json.dumps(key), encoding="utf-8")
    print(f"{len(runs)} runs in {args.out}; save each answer as run<N>/answer.json, then score")


def score(args: argparse.Namespace) -> None:
    for number, run in sorted(json.loads(args.key.read_text()).items(), key=lambda kv: kv[1]["arm"]):
        path = args.out / f"run{number}/answer.json"
        if not path.is_file():
            print(f"run {number} ({run['arm']}): NOT RUN")
            continue
        answer = json.loads(path.read_text())
        misses = []
        for i, c in enumerate(run["order"], 1):
            got = answer.get(f"R{i:02d}", "(no answer)")
            got = run["ids"].get(got, got)
            if got != CASES[c]["expect"]:
                misses.append(f"    {CASES[c]['expect']} <- {got}: {CASES[c]['request'][:60]}")
        print(f"run {number} ({run['arm']}): {len(CASES) - len(misses)}/{len(CASES)}", *misses, sep="\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True)
    p = commands.add_parser("prepare")
    p.add_argument("--old", default="main")
    p.add_argument("--new", default="WORK")
    p.add_argument("--changed", nargs="+", required=True, help="skills whose description changed")
    p.add_argument("--reps", type=int, default=3)
    p.set_defaults(run=prepare)
    s = commands.add_parser("score")
    s.set_defaults(run=score)
    for sub in (p, s):
        sub.add_argument("--out", type=Path, required=True)
        sub.add_argument("--key", type=Path, required=True, help="keep outside --out")
    args = parser.parse_args()
    if args.key.resolve().is_relative_to(args.out.resolve()):
        sys.exit("--key must be outside --out: a run must not be able to see it")
    args.run(args)


if __name__ == "__main__":
    main()
