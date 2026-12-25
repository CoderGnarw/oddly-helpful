"""Stamp the game version from a release tag.

Usage: python scripts/stamp_version.py 0.1.0

Writes game/version.txt, which the game reads at boot (GameConfig) and
shows on the title screen. The installer gets the same value from the
Inno Setup define in release.yml, so exe and installer always agree.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION_FILE = ROOT / "game" / "version.txt"
PATTERN = re.compile(r"^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$")


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: stamp_version.py <version>", file=sys.stderr)
        return 2
    version = sys.argv[1].strip().lstrip("v")
    if not PATTERN.match(version):
        print(f"version {version!r} is not X.Y.Z with an optional suffix", file=sys.stderr)
        return 2
    VERSION_FILE.write_text(version + "\n", encoding="utf-8")
    print(f"stamped version {version} into {VERSION_FILE}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
