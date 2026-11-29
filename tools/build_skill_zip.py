#!/usr/bin/env python3
"""Build (or verify) skill.zip — the installable `shipwright/` directory, nothing else.

    python3 tools/build_skill_zip.py            # write ./skill.zip
    python3 tools/build_skill_zip.py --verify   # check an existing skill.zip

It ships what git tracks. That is deliberate: a zip built from a dirty working
tree can contain a file nobody reviewed, and one built from `find` can contain
editor droppings, `.DS_Store`, or a local experiment. `git ls-files` is the only
manifest that matches what a reader of the repository would see.

Standard library only, so `python3 tools/build_skill_zip.py` works in a fresh
clone with nothing installed.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import zipfile
from pathlib import Path

SKILL_DIR = "shipwright"
ARCHIVE = "skill.zip"

# Present in every build. If one of these goes missing the zip is not a skill,
# and finding that out after publishing a release is expensive.
REQUIRED = (
    "shipwright/SKILL.md",
    "shipwright/agents/openai.yaml",
    "shipwright/references/convention-detection.md",
    "shipwright/references/content-sources.md",
)


def repo_root() -> Path:
    out = subprocess.run(
        ["git", "rev-parse", "--show-toplevel"],
        capture_output=True,
        text=True,
        check=False,
    )
    if out.returncode != 0:
        sys.exit("not inside a git repository")
    return Path(out.stdout.strip())


def tracked_files(root: Path) -> list[str]:
    out = subprocess.run(
        ["git", "ls-files", "-z", SKILL_DIR],
        cwd=root,
        capture_output=True,
        text=True,
        check=True,
    )
    return sorted(p for p in out.stdout.split("\0") if p)


def check_manifest(names: list[str]) -> list[str]:
    problems = [f"missing from the archive: {r}" for r in REQUIRED if r not in names]
    strays = [n for n in names if not n.startswith(f"{SKILL_DIR}/")]
    problems += [f"outside {SKILL_DIR}/: {s}" for s in strays]
    return problems


def build(root: Path) -> int:
    files = tracked_files(root)
    if not files:
        sys.exit(f"git tracks no files under {SKILL_DIR}/ — commit the skill first")

    problems = check_manifest(files)
    if problems:
        for p in problems:
            print(f"  FAIL  {p}")
        return 1

    target = root / ARCHIVE
    # No compresslevel argument: it landed in 3.7 and the point of this script is
    # to run anywhere python3 does.
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        for name in files:
            z.write(root / name, arcname=name)

    size = target.stat().st_size
    print(f"  ok    {ARCHIVE}: {len(files)} files, {size:,} bytes")
    for name in files:
        print(f"        {name}")
    return 0


def verify(root: Path) -> int:
    target = root / ARCHIVE
    if not target.exists():
        sys.exit(f"{ARCHIVE} does not exist — build it first")

    with zipfile.ZipFile(target) as z:
        bad = z.testzip()
        if bad is not None:
            print(f"  FAIL  corrupt entry: {bad}")
            return 1
        names = sorted(z.namelist())

    problems = check_manifest(names)

    # The archive must match what git tracks right now. A stale zip that still
    # opens is the failure mode this catches.
    tracked = tracked_files(root)
    for extra in sorted(set(names) - set(tracked)):
        problems.append(f"in the archive but not tracked: {extra}")
    for absent in sorted(set(tracked) - set(names)):
        problems.append(f"tracked but not in the archive: {absent}")

    if problems:
        for p in problems:
            print(f"  FAIL  {p}")
        return 1

    print(f"  ok    {ARCHIVE} matches the {len(names)} tracked files under {SKILL_DIR}/")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument(
        "--verify",
        action="store_true",
        help="check an existing skill.zip instead of writing one",
    )
    args = ap.parse_args()

    root = repo_root()
    return verify(root) if args.verify else build(root)


if __name__ == "__main__":
    sys.exit(main())
