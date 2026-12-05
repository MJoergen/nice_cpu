#!/usr/bin/env python3
"""Test niceemu --snap (emulator/README.md, Snapshots).

test/snap.nasm leaves a screen whose every pixel follows from
doc/DEVICES.md: the text of §1.1 in blank glyphs and the blocks of §1.8,
with the cursor of §1.4, the chunky mode of §1.10, or the bitmap mode
of §1.12, and the sprites of §13 over it, some partly off an edge. The
run dumps the memory that the frame is drawn from, and this script
draws the frame from the dump by those sections, 1280×1024, or 1280×800
with -2004, and compares every pixel with the PNG, which it reads with
zlib alone. The cursor is drawn whatever its blink.

Then the usage errors of --snap.
"""

from __future__ import annotations

import os
import re
import struct
import subprocess
import sys
import tempfile
import zlib
from typing import Dict, List, Optional, Tuple

HERE = os.path.dirname(os.path.abspath(__file__))
NICEEMU = os.environ.get("NICEEMU", os.path.join(HERE, "..", "zig-out", "bin", "niceemu"))
NICEASM = os.path.join(HERE, "..", "..", "assembler", "niceasm.py")

WIDTH = 1280
COLS = 80
CURSOR = 0xFFFFFF80
FONT_BASE = 0xFFFFFF86
MODE = 0xFFFFFF87
SPRITES = 0xFFFD0000
SPR_PAL = 0xFFFD1000
PALETTE = 0xFFFD2000
SPR_BMP = 0xFFFD4000
WORDS = 20480

Rgb = Tuple[int, int, int]


def glyph_row(code: int, r: int) -> int:
    """Row r of the glyph of `code` in the character ROM, for the codes
    whose glyphs DEVICES.md §1.8 defines: blank, and four blocks."""
    if code < 0x20 or code == 0x7F or 0x9A <= code <= 0x9F:
        return 0
    if code == 0x80:  # the upper half block
        return 0xFFFF if r < 16 else 0
    if code == 0x84:  # the lower half block
        return 0xFFFF if r >= 16 else 0
    if code == 0x88:  # the full block
        return 0xFFFF
    if code == 0x8C:  # the left half block
        return 0xFF00
    raise ValueError(f"no glyph known for code {code:#x}")


def nibbles(w: int, shift: int) -> Rgb:
    return (((w >> shift) & 0xF) * 0x11, ((w >> (shift - 4)) & 0xF) * 0x11, ((w >> (shift - 8)) & 0xF) * 0x11)


def rgb24(w: int) -> Rgb:
    return ((w >> 16) & 0xFF, (w >> 8) & 0xFF, w & 0xFF)


def draw(mem: Dict[int, int], base: int, rows: int, invert: bool) -> List[bytearray]:
    """The frame of DEVICES.md §1.3, from the words of `mem`, as lines of
    RGB bytes: `rows` rows of text, 32 lines each."""
    height = rows * 32
    lines = [bytearray(3 * WIDTH) for _ in range(height)]
    mode = mem[MODE]
    kind = mode & 0xFF
    if kind == 0:
        assert mem[FONT_BASE] == 0, "the test knows only the character ROM"
        state, ccol, crow = mem[CURSOR], mem[CURSOR + 1], mem[CURSOR + 2]
        cursor_cell = crow * COLS + ccol if state & 0x40 and ccol < COLS and crow < 32 else -1
        small = state & 0x10 != 0
        for cell in range(rows * COLS):
            w = mem[base + cell]
            bg = bytes(nibbles(w, 28))
            fg = bytes(nibbles(w ^ (0xFFF00 if invert else 0), 16))
            x0 = cell % COLS * 16
            y0 = cell // COLS * 32
            for r in range(32):
                bits = glyph_row(w & 0xFF, r)
                on, off = fg, bg
                if cell == cursor_cell and (not small or r >= 28):
                    on, off = bg, fg
                lines[y0 + r][3 * x0 : 3 * x0 + 48] = b"".join(on if bits & (0x8000 >> x) else off for x in range(16))
    elif kind == 1:
        for y in range(height // 8):
            line = b"".join(bytes(nibbles(mem[base + 160 * y + x], 28)) * 8 for x in range(160))
            for k in range(8):
                lines[8 * y + k][:] = line
    elif kind == 2:
        pal = [rgb24(mem[PALETTE + v]) for v in range(256)]
        for y in range(height // 4):
            px = []
            for x in range(320):
                v = (mem[base + 80 * y + x // 4] >> (8 * (x % 4))) & 0xFF
                px.append(bytes(pal[v]) * 4)
            line = b"".join(px)
            for k in range(4):
                lines[4 * y + k][:] = line
    else:
        raise ValueError(f"mode {mode:#x}")
    if mode & 0x100:
        grid_rows = height // 2
        for n in range(127, -1, -1):
            ctl = mem[SPRITES + 2 * n + 1]
            if not ctl & 0x80000000:
                continue
            pos = mem[SPRITES + 2 * n]
            x0 = (pos & 0xFFFF) - ((pos & 0x8000) << 1)
            y0 = (pos >> 16) - ((pos & 0x80000000) >> 15)
            bmp = SPR_BMP + 128 * (ctl & 0x7F)
            for r in range(32):
                gy = y0 + r
                if not 0 <= gy < grid_rows:
                    continue
                for c in range(32):
                    idx = (mem[bmp + 4 * r + c // 8] >> (28 - 4 * (c % 8))) & 0xF
                    gx = x0 + c
                    if idx == 0 or not 0 <= gx < 640:
                        continue
                    color = bytes(rgb24(mem[SPR_PAL + 16 * n + idx])) * 2
                    for k in range(2):
                        lines[2 * gy + k][6 * gx : 6 * gx + 6] = color
    return lines


def read_png(path: str) -> Tuple[int, int, List[bytes]]:
    """The width, the height, and the RGB lines of a PNG of png.zig: 8-bit
    RGB, not interlaced, every line with filter 0."""
    with open(path, "rb") as f:
        b = f.read()
    assert b[:8] == b"\x89PNG\r\n\x1a\n", "no PNG signature"
    at = 8
    idat = b""
    width = height = 0
    while at < len(b):
        (n,) = struct.unpack(">I", b[at : at + 4])
        kind = b[at + 4 : at + 8]
        data = b[at + 8 : at + 8 + n]
        (crc,) = struct.unpack(">I", b[at + 8 + n : at + 12 + n])
        assert crc == zlib.crc32(kind + data), f"bad CRC of {kind!r}"
        if kind == b"IHDR":
            width, height, depth, color, comp, filt, lace = struct.unpack(">IIBBBBB", data)
            assert (depth, color, comp, filt, lace) == (8, 2, 0, 0, 0), "not 8-bit RGB without interlace"
        elif kind == b"IDAT":
            idat += data
        at += 12 + n
    raw = zlib.decompress(idat)
    stride = 1 + 3 * width
    assert len(raw) == stride * height, "wrong size of the pixels"
    lines = []
    for y in range(height):
        assert raw[y * stride] == 0, f"line {y} has filter {raw[y * stride]}"
        lines.append(raw[y * stride + 1 : (y + 1) * stride])
    return width, height, lines


DUMP = re.compile(r"^([0-9a-f]{8}):((?: [0-9a-f]{8})+)$")


def run_case(binary: str, tmp: str, name: str, keys: str, flags: List[str]) -> Optional[str]:
    """Run snap.bin with the console bytes `keys` and `flags`, and return
    what is wrong with the PNG, or None."""
    big = "-2004" not in flags
    base = 0xFFFF0000 if big else 0x400
    rows = 32 if big else 25
    png = os.path.join(tmp, name + ".png")
    inp = os.path.join(tmp, "in")
    with open(inp, "w") as f:
        f.write(keys)
    dumps = [(base, WORDS), (CURSOR, 3), (FONT_BASE, 2), (PALETTE, 256), (SPRITES, 256), (SPR_PAL, 2048), (SPR_BMP, 16384)]
    cmd = [NICEEMU, "--snap", png, "-i", inp, *flags]
    for a, n in dumps:
        cmd += ["-d", f"{a:#x}:{n}"]
    p = subprocess.run(cmd + [binary], capture_output=True, text=True)
    if p.returncode != 0:
        return f"exit status {p.returncode}: {p.stderr.strip()}"
    mem: Dict[int, int] = {}
    for line in p.stdout.splitlines():
        m = DUMP.match(line)
        if m:
            a = int(m.group(1), 16)
            for i, w in enumerate(m.group(2).split()):
                mem[(a + i) & 0xFFFFFFFF] = int(w, 16)
    want = draw(mem, base, rows, "--invert-fg" in flags)
    width, height, got = read_png(png)
    if (width, height) != (WIDTH, len(want)):
        return f"{width}x{height}, not {WIDTH}x{len(want)}"
    for y in range(height):
        if got[y] != want[y]:
            x = next(i for i in range(len(got[y])) if got[y][i] != want[y][i]) // 3
            return f"pixel ({x}, {y}) is {got[y][3 * x : 3 * x + 3].hex()}, not {want[y][3 * x : 3 * x + 3].hex()}"
    return None


CASES = [
    ("text", "01`", []),
    ("text2004", "01p", ["-2004"]),
    ("textinvert", "00@", ["--invert-fg"]),
    ("chunky", "11`", []),
    ("chunky2004", "11`", ["-2004"]),
    ("bitmap", "21`", []),
    ("bitmap2004", "21`", ["-2004"]),
    ("bitmapalone", "20`", []),
]


def errors(tmp: str, binary: str) -> List[str]:
    """The usage errors of --snap: each status 1 with its message."""
    fails = []
    checks = [
        (["--snap", os.path.join(tmp, "x.png"), "--link", "0"], "niceemu: --snap cannot be given with --link or --window\n"),
        (["--snap", os.path.join(tmp, "x.png"), "--window"], "niceemu: --snap cannot be given with --link or --window\n"),
        (["--snap", os.path.join(tmp, "no", "x.png")], f"niceemu: cannot write {os.path.join(tmp, 'no', 'x.png')}: FileNotFound\n"),
        (["--snap", tmp], f"niceemu: cannot write {tmp}: IsDir\n"),
    ]
    for args, msg in checks:
        p = subprocess.run([NICEEMU, *args, binary], capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if p.returncode != 1 or p.stderr != msg or p.stdout:
            fails.append(f"{' '.join(args)}: status {p.returncode}, stderr {p.stderr!r}, not {msg!r}")
    return fails


def main() -> int:
    fails = 0
    with tempfile.TemporaryDirectory() as tmp:
        binary = os.path.join(tmp, "snap.bin")
        subprocess.run([sys.executable, NICEASM, "-o", binary, os.path.join(HERE, "snap.nasm")], check=True)
        for name, keys, flags in CASES:
            err = run_case(binary, tmp, name, keys, flags)
            if err:
                print(f"FAIL snap {name}: {err}")
                fails += 1
            else:
                print(f"PASS snap {name}")
        for err in errors(tmp, binary):
            print(f"FAIL snap error {err}")
            fails += 1
        if not fails:
            print("PASS snap errors")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
