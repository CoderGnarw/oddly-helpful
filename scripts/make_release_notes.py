"""Build release-notes.md for a GitHub Release from CHANGELOG.md.

Usage: python scripts/make_release_notes.py 0.1.0-pre.1 release-notes.md

Pulls the section headed like the version, then appends a short, honest
"what to expect" block: how to install, the unsigned-installer note, and
where known issues live. Friendly notes ship to players, not just devs.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHANGELOG = ROOT / "CHANGELOG.md"

FOOTER = """

## Installing

Download `OddlyHelpful-Setup-v{version}.exe` below and run it. If Windows
SmartScreen says the publisher is unknown (the installer is unsigned in
v1), choose **More info**, then **Run anyway**. The full step-by-step
version is the install guide in the repository.

Your saves live in your user data folder and survive updates and
uninstalls. To remove the game later: Windows Settings, Apps, Oddly
Helpful, Uninstall.

## Known issues

Honest rough edges (placeholder art and sound, unsigned installer) are
listed in KNOWN_ISSUES.md in the repository. Found a bug? GitHub Issues
has a friendly template, and the game log beside your saves makes reports
fast to fix.
"""


def extract_section(text: str, version: str) -> str:
    heading = re.compile(r"^## \[" + re.escape(version) + r"\].*$", re.MULTILINE)
    match = heading.search(text)
    if not match:
        return (
            f"Oddly Helpful v{version}. "
            "See the repository CHANGELOG for the rolling list of changes."
        )
    rest = text[match.end():]
    next_heading = re.search(r"^## \[", rest, re.MULTILINE)
    section = rest[: next_heading.start()] if next_heading else rest
    return section.strip()


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: make_release_notes.py <version> <output.md>", file=sys.stderr)
        return 2
    version = sys.argv[1].strip().lstrip("v")
    out_path = Path(sys.argv[2])
    changelog = CHANGELOG.read_text(encoding="utf-8")
    body = extract_section(changelog, version)
    notes = body + FOOTER.format(version=version) + "\n"
    out_path.write_text(notes, encoding="utf-8")
    print(f"wrote {out_path} ({len(notes)} chars) for v{version}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
