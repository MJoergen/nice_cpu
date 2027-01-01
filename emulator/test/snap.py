#!/usr/bin/env python3
"""Test niceemu --snap (emulator/README.md, Snapshots and video).

test/snap.nasm leaves a screen whose every pixel follows from
doc/DEVICES.md: the text of §1.1 in blank glyphs and the blocks of §1.8,
with the cursor of §1.4 and with or without the attributes of §1.1,
the chunky mode of §1.10, the bitmap mode of §1.12, or the
high-resolution mode of §1.13, with one palette or one for each row,
and the sprites of §13 over it, some
partly off an edge, some mirrored, magnified, with a width or a height,
or behind the foreground of the screen, and some of 8 bits a pixel. The run dumps the memory that the frame is drawn from, and this script
draws the frame from the dump by those sections, 1280×1024, or 1280×800
with -2004, and compares every pixel with the PNG, which it reads with
zlib alone. The cursor and the blinking cells are drawn in the on half
of the blink.

--frames DIR: a program shows a blinking cursor on a blue cell, and
writes a white block into the cell beside it at a known step, with
TIME_SKIP between, under --step-time. File N is the screen at the step
where the frame counter counts from N to N + 1, so the files are as
many as the counter reads at the halt, the block shows from the file of
the frame of its write on, and the cursor is on in the files whose
number divided by 15 is even. With the attributes on, an underlined
cell shows its underline, and a blinking cell and a steady cursor on a
blinking cell blink in the same phase as the cursor.

A run into the directory of a longer run leaves its own frames alone
there, and every file that is not named as a frame. The file of --wav may
lie in the directory that --frames makes. A directory with the name of a
frame, and a directory that cannot be written, are errors before the run.

Then the usage errors of --snap and --frames.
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
ROW_PAL = 0xFFFD3000
SPR_BMP = 0xFFFD4000
WORDS = 40960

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


def attr_colors(w: int) -> int:
    """The word with the colors that the attributes of §1.1 show: the
    blue of each color is its top 3 bits b, made 4 bits as b<<1 | b>>2."""
    for shift in (8, 20):
        b = (w >> (shift + 1)) & 7
        w = w & ~(0xF << shift) | (b << 1 | b >> 2) << shift
    return w


def rgb24(w: int) -> Rgb:
    return ((w >> 16) & 0xFF, (w >> 8) & 0xFF, w & 0xFF)


def draw(mem: Dict[int, int], base: int, rows: int, invert: bool) -> List[bytearray]:
    """The frame of DEVICES.md §1.3, from the words of `mem`, as lines of
    RGB bytes: `rows` rows of text, 32 lines each."""
    height = rows * 32
    lines = [bytearray(3 * WIDTH) for _ in range(height)]
    # Whether each pixel is foreground, which hides a sprite with the bit
    # behind (§13.2): a pixel of a glyph, or one whose color, byte, or
    # 4 bits are not 0.
    front = [bytearray(WIDTH) for _ in range(height)]
    mode = mem[MODE]
    kind = mode & 0xFF
    attrs = mode & 0x200 != 0 and kind == 0
    if kind == 0:
        assert mem[FONT_BASE] == 0, "the test knows only the character ROM"
        state, ccol, crow = mem[CURSOR], mem[CURSOR + 1], mem[CURSOR + 2]
        cursor_cell = crow * COLS + ccol if state & 0x40 and ccol < COLS and crow < 32 else -1
        small = state & 0x10 != 0
        for cell in range(rows * COLS):
            w = mem[base + cell]
            c = attr_colors(w) if attrs else w
            bg = bytes(nibbles(c, 28))
            fg = bytes(nibbles(c ^ (0xFFF00 if invert else 0), 16))
            x0 = cell % COLS * 16
            y0 = cell // COLS * 32
            for r in range(32):
                bits = glyph_row(w & 0xFF, r)
                if attrs and w & 0x100 and r in (28, 29):
                    bits = 0xFFFF
                on, off = fg, bg
                if cell == cursor_cell and (not small or r >= 28):
                    on, off = bg, fg
                lines[y0 + r][3 * x0 : 3 * x0 + 48] = b"".join(on if bits & (0x8000 >> x) else off for x in range(16))
                front[y0 + r][x0 : x0 + 16] = bytes(1 if bits & (0x8000 >> x) else 0 for x in range(16))
    elif kind == 1:
        for y in range(height // 8):
            line = b"".join(bytes(nibbles(mem[base + 160 * y + x], 28)) * 8 for x in range(160))
            fline = b"".join(bytes([mem[base + 160 * y + x] >> 20 != 0]) * 8 for x in range(160))
            for k in range(8):
                lines[8 * y + k][:] = line
                front[8 * y + k][:] = fline
    elif kind == 2:
        pal = [rgb24(mem[PALETTE + v]) for v in range(256)]
        for y in range(height // 4):
            px = []
            fpx = []
            for x in range(320):
                v = (mem[base + 80 * y + x // 4] >> (8 * (x % 4))) & 0xFF
                px.append(bytes(pal[v]) * 4)
                fpx.append(bytes([v != 0]) * 4)
            line = b"".join(px)
            fline = b"".join(fpx)
            for k in range(4):
                lines[4 * y + k][:] = line
                front[4 * y + k][:] = fline
    elif kind == 3:
        for y in range(height // 2):
            p = mem[ROW_PAL + y] if mode & 0x400 else 0
            pal = [rgb24(mem[PALETTE + 16 * p + v]) for v in range(16)]
            values = [(mem[base + 80 * y + x // 8] >> (4 * (x % 8))) & 0xF for x in range(640)]
            line = b"".join(bytes(pal[v]) * 2 for v in values)
            fline = b"".join(bytes([v != 0]) * 2 for v in values)
            for k in range(2):
                lines[2 * y + k][:] = line
                front[2 * y + k][:] = fline
    else:
        raise ValueError(f"mode {mode:#x}")
    if mode & 0x100:
        under = [bytes(line) for line in lines]
        grid_rows = height // 2
        for n in range(127, -1, -1):
            ctl = mem[SPRITES + 2 * n + 1]
            if not ctl & 0x80000000:
                continue
            pos = mem[SPRITES + 2 * n]
            x0 = (pos & 0xFFFF) - ((pos & 0x8000) << 1)
            y0 = (pos >> 16) - ((pos & 0x80000000) >> 15)
            bmp = SPR_BMP + 128 * (ctl & 0x7F)
            # The columns and the rows of the grid that it covers.
            cols = (ctl >> 14) & 0x7F or (64 if ctl & 0x400 else 32)
            high = (ctl >> 21) & 0x7F or (64 if ctl & 0x800 else 32)
            behind = ctl & 0x1000 != 0
            deep = ctl & 0x2000 != 0
            if deep:
                bmp = SPR_BMP + 256 * ((ctl & 0x7F) // 2)
            for h in range(high):
                gy = y0 + h
                if not 0 <= gy < grid_rows:
                    continue
                r = 32 * (high - 1 - h if ctl & 0x200 else h) // high
                for g in range(cols):
                    gx = x0 + g
                    c = 32 * (cols - 1 - g if ctl & 0x100 else g) // cols
                    if deep:
                        idx = (mem[bmp + 8 * r + c // 4] >> (8 * (c % 4))) & 0xFF
                    else:
                        idx = (mem[bmp + 4 * r + c // 8] >> (28 - 4 * (c % 8))) & 0xF
                    if idx == 0 or not 0 <= gx < 640:
                        continue
                    color = bytes(rgb24(mem[PALETTE + idx if deep else SPR_PAL + 16 * n + idx]))
                    for y in (2 * gy, 2 * gy + 1):
                        for x in (2 * gx, 2 * gx + 1):
                            hidden = behind and front[y][x]
                            lines[y][3 * x : 3 * x + 3] = under[y][3 * x : 3 * x + 3] if hidden else color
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
    dumps = [(base, WORDS), (CURSOR, 3), (FONT_BASE, 2), (PALETTE, 256), (ROW_PAL, 512), (SPRITES, 256), (SPR_PAL, 2048), (SPR_BMP, 16384)]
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
    ("attrs", "02`", []),
    ("attrssprites", "03`", []),
    ("attrs2004", "03p", ["-2004"]),
    ("attrsinvert", "02@", ["--invert-fg"]),
    ("chunkyattrs", "13`", []),
    ("bitmapattrs", "23`", []),
    ("chunky", "11`", []),
    ("chunky2004", "11`", ["-2004"]),
    ("bitmap", "21`", []),
    ("bitmap2004", "21`", ["-2004"]),
    ("bitmapalone", "20`", []),
    ("hires", "31`", []),
    ("hires2004", "31`", ["-2004"]),
    ("hiresalone", "30`", []),
    ("hiresattrs", "33`", []),
    ("rowpal", "35`", []),
    ("rowpal2004", "35`", ["-2004"]),
    ("rowpalall", "37`", []),
    ("rowpalbitmap", "25`", []),
    ("rowpaltext", "05`", []),
]


# The program of --frames, and the steps of its two writes and of its
# HALT, five instructions of 3 words and the HALT: the blue cell and
# the cursor at steps 0 and 1, a skip of
# SKIP_1 wait steps from step 3, the white block at step 3 + SKIP_1, a
# skip of SKIP_2 from the step after the next, and the HALT after it.
SKIP_1 = 666666
SKIP_2 = 133333
BLOCK_STEP = 3 + SKIP_1
HALT_STEP = BLOCK_STEP + 2 + SKIP_2
FRAME_US = 16667
FRAMES_PROGRAM = f"""
                MOVE    @0xFFFF0000, 0x00F00000
                MOVE    @0xFFFFFF80, 0x60
                MOVE    @0xFFFFFF5F, {SKIP_1}
                MOVE    @0xFFFF0001, 0x000FFF88
                MOVE    @0xFFFFFF5F, {SKIP_2}
                HALT
"""


def check_frames(tmp: str) -> List[str]:
    """--frames: the number of files, the block from the right file on,
    and the blink of the cursor."""
    src = os.path.join(tmp, "frames.nasm")
    binary = os.path.join(tmp, "frames.bin")
    with open(src, "w") as f:
        f.write(FRAMES_PROGRAM)
    subprocess.run([sys.executable, NICEASM, "-o", binary, src], check=True)
    out = os.path.join(tmp, "frames", "sub")
    p = subprocess.run([NICEEMU, "--step-time", "--frames", out, "-d", "0xffffff10:1", binary], capture_output=True, text=True)
    if p.returncode != 0:
        return [f"exit status {p.returncode}: {p.stderr.strip()}"]
    steps = HALT_STEP + 1
    count = steps // FRAME_US
    fails = []
    if f"Halted (HALT) after {steps} steps, PC=00000010" not in p.stdout.splitlines():
        fails.append(f"not the run of {steps} steps:\n{p.stdout}")
    if f"ffffff10: {count:08x}" not in p.stdout.splitlines():
        fails.append(f"the frame counter does not read {count}:\n{p.stdout}")
    names = sorted(os.listdir(out))
    if names != [f"{n:06d}.png" for n in range(count)]:
        return fails + [f"files {names[:3]}...{names[-3:]}, not 000000.png to {count - 1:06d}.png"]
    black, blue, white = b"\x00\x00\x00", b"\x00\x00\xff", b"\xff\xff\xff"
    first_block = BLOCK_STEP // FRAME_US
    for n, name in enumerate(names):
        width, height, lines = read_png(os.path.join(out, name))
        if (width, height) != (WIDTH, 1024):
            fails.append(f"{name} is {width}x{height}")
            continue
        cursor = lines[0][0:3]
        want_cursor = black if n // 15 % 2 == 0 else blue
        if cursor != want_cursor:
            fails.append(f"{name}: the cursor's cell is {cursor.hex()}, not {want_cursor.hex()}")
        block = lines[0][3 * 16 : 3 * 16 + 3]
        want_block = white if n >= first_block else black
        if block != want_block:
            fails.append(f"{name}: the block's cell is {block.hex()}, not {want_block.hex()}")
    return fails


# The program of the attributes under --frames: the mode word 0x200, a
# white full block on black that blinks in cell 0, an underlined blank
# in cell 1, and in cell 2 a blank, magenta on green, that blinks, with
# a steady cursor on it, then a skip of some 36 frames.
ATTR_FRAMES_PROGRAM = """
                MOVE    @0xFFFFFF87, 0x200
                MOVE    @0xFFFF0000, 0x001FFE88
                MOVE    @0xFFFF0001, 0x000FFF20
                MOVE    @0xFFFF0002, 0x0F1F0E20
                MOVE    @0xFFFFFF81, 2
                MOVE    @0xFFFFFF80, 0x40
                MOVE    @0xFFFFFF5F, 600000
                HALT
"""


def check_attr_frames(tmp: str) -> List[str]:
    """--frames with the attributes: the blinking block is on in the files
    whose number divided by 15 is even, as a blinking cursor is, the
    underline is in every file, and a steady cursor on a blinking blank
    shows the foreground in both halves (DEVICES.md §1.4)."""
    src = os.path.join(tmp, "attrframes.nasm")
    binary = os.path.join(tmp, "attrframes.bin")
    with open(src, "w") as f:
        f.write(ATTR_FRAMES_PROGRAM)
    subprocess.run([sys.executable, NICEASM, "-o", binary, src], check=True)
    out = os.path.join(tmp, "attrframes")
    p = subprocess.run([NICEEMU, "--step-time", "--frames", out, binary], capture_output=True, text=True)
    if p.returncode != 0:
        return [f"exit status {p.returncode}: {p.stderr.strip()}"]
    names = sorted(os.listdir(out))
    if len(names) < 31:
        return [f"only {len(names)} files"]
    black, white, magenta = b"\x00\x00\x00", b"\xff\xff\xff", b"\xff\x00\xff"
    fails = []
    for n, name in enumerate(names):
        _, _, lines = read_png(os.path.join(out, name))
        on = n // 15 % 2 == 0
        got = {
            "the block": (lines[10][3 * 8 : 3 * 8 + 3], white if on else black),
            "the blank above the underline": (lines[27][3 * 20 : 3 * 20 + 3], black),
            "the underline": (lines[28][3 * 20 : 3 * 20 + 3], white),
            "the cursor": (lines[10][3 * 40 : 3 * 40 + 3], magenta),
        }
        for what, (have, want) in got.items():
            if have != want:
                fails.append(f"{name}: {what} is {have.hex()}, not {want.hex()}")
    return fails


def halt_after(tmp: str, frames: int) -> str:
    """A program that halts after `frames` frames and less than one more:
    the MOVE, the wait steps of its skip, and the HALT."""
    src = os.path.join(tmp, f"skip{frames}.nasm")
    binary = os.path.join(tmp, f"skip{frames}.bin")
    with open(src, "w") as f:
        f.write(f"                MOVE    @0xFFFFFF5F, {frames * FRAME_US + 100}\n                HALT\n")
    subprocess.run([sys.executable, NICEASM, "-o", binary, src], check=True)
    return binary


def check_replace(tmp: str) -> List[str]:
    """--frames DIR replaces the frames of an earlier run in DIR and keeps
    everything else, and finds a DIR that it cannot use before the run."""
    fails = []
    long, short, none = halt_after(tmp, 8), halt_after(tmp, 3), halt_after(tmp, 0)

    def run(out: str, binary: str, *more: str) -> "subprocess.CompletedProcess[str]":
        return subprocess.run([NICEEMU, "--step-time", "--frames", out, *more, binary], capture_output=True, text=True)

    def frames(n: int) -> List[str]:
        return [f"{i:06d}.png" for i in range(n)]

    def make(path: str) -> None:
        with open(path, "w") as f:
            f.write("old\n")

    def expect_error(what: str, p: "subprocess.CompletedProcess[str]", msg: str) -> None:
        if p.returncode != 1 or p.stderr != msg or p.stdout:
            fails.append(f"{what}: status {p.returncode}, stderr {p.stderr!r}, not {msg!r}")

    # The sound in the directory that --frames makes, and the frames of a
    # longer run, with names that stay, one of seven digits, and a link.
    out = os.path.join(tmp, "replace")
    p = run(out, long, "--wav", os.path.join(out, "run.wav"))
    if p.returncode != 0:
        return [f"--wav in a new DIR: exit status {p.returncode}: {p.stderr.strip()}"]
    if sorted(os.listdir(out)) != frames(8) + ["run.wav"]:
        fails.append(f"the long run leaves {sorted(os.listdir(out))}")
    stay = ["notes.txt", "12345.png", "000001.PNG", "a000001.png", "000002.png.bak", "00000a.png", "000003png", ".png"]
    for name in stay + ["0000010.png"]:
        make(os.path.join(out, name))
    os.mkdir(os.path.join(out, "sub"))
    make(os.path.join(out, "sub", "000005.png"))
    os.symlink("notes.txt", os.path.join(out, "000009.png"))
    p = run(out, short)
    if p.returncode != 0:
        fails.append(f"the short run: exit status {p.returncode}: {p.stderr.strip()}")
    want = sorted(frames(3) + stay + ["run.wav", "sub"])
    if sorted(os.listdir(out)) != want:
        fails.append(f"the short run leaves {sorted(os.listdir(out))}, not {want}")
    for name in stay + [os.path.join("sub", "000005.png")]:
        path = os.path.join(out, name)
        if not os.path.exists(path):
            fails.append(f"{name} is gone")
            continue
        with open(path) as f:
            if f.read() != "old\n":
                fails.append(f"{name} changed")

    # A run of less than a frame leaves none.
    p = run(out, none)
    left = [n for n in frames(8) if os.path.exists(os.path.join(out, n))]
    if p.returncode != 0 or left:
        fails.append(f"a run of no frame: exit status {p.returncode}, leaves {left}")

    # A directory with the name of a frame: nothing is removed.
    out = os.path.join(tmp, "dirname")
    os.makedirs(os.path.join(out, "000001.png"))
    for name in ("000000.png", "000002.png"):
        make(os.path.join(out, name))
    expect_error("a directory named as a frame", run(out, short), f"niceemu: cannot remove {out}/000001.png: IsDir\n")
    for name in ("000000.png", "000002.png"):
        path = os.path.join(out, name)
        if not os.path.exists(path) or os.path.getsize(path) != 4:
            fails.append(f"a directory named as a frame: {name} is gone or changed")

    # A DIR that cannot be written, found by a run that writes no frame.
    # Root writes anywhere, so this is skipped for root.
    if os.geteuid() != 0:
        out = os.path.join(tmp, "locked")
        os.mkdir(out)
        make(os.path.join(out, "000000.png"))
        os.chmod(out, 0o555)
        expect_error("a DIR that cannot be written", run(out, none), f"niceemu: cannot write {out}: AccessDenied\n")
        # One that can be written and not read.
        os.chmod(out, 0o333)
        expect_error("a DIR that cannot be read", run(out, none), f"niceemu: cannot read {out}: AccessDenied\n")
        os.chmod(out, 0o755)
        if os.listdir(out) != ["000000.png"]:
            fails.append(f"a DIR that cannot be used: it holds {os.listdir(out)}")
    return fails


def errors(tmp: str, binary: str) -> List[str]:
    """The usage errors of --snap and --frames: each status 1 with its
    message."""
    fails = []
    afile = os.path.join(tmp, "afile")
    with open(afile, "w") as f:
        f.write("x")
    checks = [
        (["--frames", tmp, "--step-time", "--link", "0"], "niceemu: --frames cannot be given with --link or --window\n"),
        (["--frames", tmp, "--step-time", "--window"], "niceemu: --frames cannot be given with --link or --window\n"),
        (["--frames", tmp], "niceemu: --frames needs --step-time\n"),
        (["--frames", os.path.join(afile, "d"), "--step-time"], f"niceemu: cannot make {os.path.join(afile, 'd')}: NotDir\n"),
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
        errs = check_frames(tmp)
        for err in errs:
            print(f"FAIL frames {err}")
        fails += len(errs)
        if not errs:
            print("PASS frames")
        errs = check_attr_frames(tmp)
        for err in errs:
            print(f"FAIL frames attributes {err}")
        fails += len(errs)
        if not errs:
            print("PASS frames attributes")
        errs = check_replace(tmp)
        for err in errs:
            print(f"FAIL frames replaced: {err}")
        fails += len(errs)
        if not errs:
            print("PASS frames replaced")
        if not fails:
            print("PASS snap errors")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
