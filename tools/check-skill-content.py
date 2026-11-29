#!/usr/bin/env python3
"""Deterministic content checks for .agents/skills: frontmatter, references, quoted checks.

Errors exit 1. Growth warnings (with --base REF) never fail: size is a prompt to look, not a defect.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

MAX_DESCRIPTION = 1024
GROWTH_RATIO = 1.15
# Files that quote questions verbatim -> the file that defines them.
QUOTE_SOURCES = {
    "refining-game-prototypes/references/blind-spot-checks.md": "stage-checks.md",
    "refining-game-prototypes/references/play-input.md": "stage-checks.md",
}

LOCAL_PATH = re.compile(r"(?:`|\]\()((?:references|scripts|assets|tools)/[\w./-]+\.\w+)")
MD_LINK = re.compile(r"\]\(([\w./-]+\.md)(?:#[\w-]+)?\)")
NAMED_SECTION = re.compile(r"\*([A-Z][^*`\n]+)\*\s*(?:in\s+|\()`([\w./-]+\.md)`")
NUMBERED_SECTION = re.compile(r"`([\w./-]+\.md)`\s*\(?(?:section\s+|§\s*)(\d+(?:\.\d+[a-z]?)?)")


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def headings(text: str) -> list[str]:
    body = re.sub(r"^```.*?^```", "", text, flags=re.S | re.M)
    return [h.strip() for h in re.findall(r"^#+\s+(.*)$", body, flags=re.M)]


def resolve(doc: Path, skill: Path, target: str) -> Path | None:
    for base in (doc.parent, skill, skill / "references"):
        if (base / target).is_file():
            return base / target
    return None


def check_frontmatter(skill: Path, text: str) -> list[str]:
    match = re.match(r"---\n(.*?)\n---\n", text, flags=re.S)
    if not match:
        return ["no frontmatter"]
    fields = dict(re.findall(r"^(name|description):[ \t]*(.*)$", match[1], flags=re.M))
    errors = []
    if fields.get("name", "").strip("\"'") != skill.name:
        errors.append(f"name {fields.get('name')!r} does not match the directory")
    raw = fields.get("description", "").strip()
    quote = raw[:1] if raw[:1] in "\"'" else ""
    value = raw[1:-1] if quote else raw
    if not value:
        errors.append("description is empty")
    if quote and (len(raw) < 2 or raw[-1] != quote):
        errors.append("description quote is not closed")
    elif quote == '"' and re.search(r'(?<!\\)"', value):
        errors.append("description has an unescaped double quote")
    elif quote == "'" and "'" in value.replace("''", ""):
        errors.append("description has an unescaped single quote")
    elif not quote and raw not in (">", "|", ">-", "|-") and re.search(r": |\s#", raw):
        errors.append("description needs quotes")
    if len(value) > MAX_DESCRIPTION:
        errors.append(f"description is {len(value)} characters (limit {MAX_DESCRIPTION})")
    return errors


def check_document(skill: Path, doc: Path) -> list[str]:
    text = doc.read_text(encoding="utf-8")
    errors = []
    for target in {*LOCAL_PATH.findall(text), *MD_LINK.findall(text)}:
        if resolve(doc, skill, target) is None:
            errors.append(f"missing file {target}")
    for title, target in NAMED_SECTION.findall(flat(text)):
        path = resolve(doc, skill, target)
        if path and not any(title.lower() in h.lower() for h in headings(path.read_text(encoding="utf-8"))):
            errors.append(f"no heading {title!r} in {target}")
    for target, number in NUMBERED_SECTION.findall(flat(text)):
        path = resolve(doc, skill, target)
        if path and not any(re.match(re.escape(number) + r"[.\s]", h)
                            for h in headings(path.read_text(encoding="utf-8"))):
            errors.append(f"no section {number} in {target}")
    source = QUOTE_SOURCES.get(f"{skill.name}/{doc.relative_to(skill).as_posix()}")
    if source:
        # Compare whole table cells: a shortened quotation must not pass as a substring.
        defined = {re.sub(r"^\*\([^)]*\)\*\s*", "", line.split("|")[1].strip())
                   for line in (doc.parent / source).read_text(encoding="utf-8").splitlines()
                   if line.startswith("| ")}
        for question in re.findall(r'"([A-Z][^"]*\?)"', flat(text)):
            if question not in defined:
                errors.append(f"quoted question not in {source}: {question!r}")
    return errors


def growth(repo: Path, base: str, doc: Path) -> str | None:
    rel = doc.relative_to(repo).as_posix()
    result = subprocess.run(["git", "-C", str(repo), "show", f"{base}:{rel}"], capture_output=True)
    if result.returncode:
        return None
    before, after = len(result.stdout), doc.stat().st_size
    if after > before * GROWTH_RATIO:
        return f"{rel}: grew {before} -> {after} bytes since {base}"
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--base", help="git ref to compare SKILL.md sizes with")
    args = parser.parse_args()
    if args.base and subprocess.run(["git", "-C", str(args.repo), "rev-parse", "--verify", "-q",
                                     f"{args.base}^{{commit}}"], capture_output=True).returncode:
        print(f"unknown --base {args.base}", file=sys.stderr)
        return 2
    entries = sorted((args.repo / ".agents/skills").glob("*/SKILL.md"))
    if not entries:
        print("no skills found", file=sys.stderr)
        return 2
    errors, documents = [], 0
    for entry in entries:
        skill = entry.parent
        errors += [f"{skill.name}/SKILL.md: {e}"
                   for e in check_frontmatter(skill, entry.read_text(encoding="utf-8"))]
        for doc in sorted(skill.rglob("*.md")):
            documents += 1
            errors += [f"{skill.name}/{doc.relative_to(skill).as_posix()}: {e}"
                       for e in check_document(skill, doc)]
        if args.base and (warning := growth(args.repo, args.base, entry)):
            print(f"warning: {warning}")
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    print(f"checked {len(entries)} skills, {documents} documents: {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
