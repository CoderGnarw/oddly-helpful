"""Generate the installer and game icon (installer/oddly-helpful.ico).

Pure Python: draws a 256x256 PNG (honey background, cream wrench head over
a terracotta handle, simple shapes first per ART_GUIDE.md), wraps that PNG
inside an ICO container, and also writes game/icon.png for the project.
Replace with finished art in the M8 pass; keep the same file names.

Run: python scripts/make_installer_icon.py
"""
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SIZE = 256


def inside(px, py, x0, y0, x1, y1):
    return x0 <= px <= x1 and y0 <= py <= y1


def draw_pixel(x, y):
    # Honey background with a soft cream inner field.
    r, g, b = 0xFF, 0xD9, 0xA0
    if inside(x, y, 18, 18, SIZE - 18, SIZE - 18):
        r, g, b = 0xFF, 0xF3, 0xE0
    # Wrench: terracotta handle diagonal from lower-left to upper-right.
    # Distance-to-line test against the handle axis.
    ax, ay, bx, by = 62, 194, 172, 84
    dx, dy = bx - ax, by - ay
    length_sq = dx * dx + dy * dy
    t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / length_sq))
    near_x, near_y = ax + t * dx, ay + t * dy
    dist = ((x - near_x) ** 2 + (y - near_y) ** 2) ** 0.5
    if dist <= 21 and t < 0.92:
        r, g, b = 0xC8, 0x69, 0x4A
    # Open jaw: ring near the top end, with a wedge cut out.
    jx, jy, jrad = 190, 66, 40
    d = ((x - jx) ** 2 + (y - jy) ** 2) ** 0.5
    angle = (y - jy) / ((x - jx) or 1)
    wedge = (x > jx) and (-0.55 < angle < 0.55)
    if 16 <= d <= jrad and not wedge:
        r, g, b = 0xC8, 0x69, 0x4A
    if inside(x, y, 66, 176, 96, 206):
        r, g, b = 0xE0, 0x78, 0x56
    return r, g, b, 255


def make_png():
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)
        for x in range(SIZE):
            raw.extend(draw_pixel(x, y))

    def chunk(tag, data):
        out = struct.pack(">I", len(data)) + tag + data
        out += struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        return out

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    return png


def write_ico(path, png):
    # ICO header: reserved, type 1 (icon), one image whose size byte 0 = 256.
    header = struct.pack("<HHH", 0, 1, 1)
    entry = struct.pack(
        "<BBBBHHII", 0, 0, 0, 0, 1, 32, len(png), struct.calcsize("<HHH") + 16
    )
    path.write_bytes(header + entry + png)
    print(f"wrote {path} ({len(png)} byte PNG inside ICO)")


def main():
    png = make_png()
    (ROOT / "game" / "icon.png").write_bytes(png)
    write_ico(ROOT / "installer" / "oddly-helpful.ico", png)
    print("icon done")


if __name__ == "__main__":
    main()
