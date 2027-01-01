#!/usr/bin/env python3
"""Checks that the four files with the names of the screen's colors agree.

runtime/colors.nasm, libc/include/nice.h, nice.zig, and nice.rs each name
the colors of a screen word (DEVICES.md §1.1): a foreground, FG, in bits
19..8, and a background, BG, in bits 31..20. Each must have the same
colors with the same values, each color must have both, the background
the foreground's components 12 bits higher, and the blank of the screen
must be a space in white on black without the underline, 0x000FFE20.
Each also names the three attributes of DEVICES.md §1.1, with their
values.

lib.nasm and libc/src/nice.c each have the 16 colors that
nice_palette_hires loads (DEVICES.md §1.13). They must be the colors of
colors.nasm in their order, each component n as the byte n * 0x11, and
then orange, 0xFF8800.

devices.nasm, nice.h, nice.zig, and nice.rs also name the screen's mode word, its
four modes, the sizes of the screen in pixels, the palettes, the frame
counter, the sprites, the keys held down, and the joysticks (DEVICES.md §1.10-§1.13,
§13, §14). Each must have every name of MODE, with the values of
DEVICES.md.
"""

import os
import re
import sys
from itertools import zip_longest
from typing import Dict, List, Optional

HERE = os.path.dirname(os.path.abspath(__file__))
RUNTIME = os.path.dirname(HERE)

# The file, and the pattern of a color's line: its kind, FG or BG, its
# name, and its value. Zig names them in lower case.
FILES = {
    "colors.nasm": r"^NICE_(FG|BG)_(\w+) +\.EQU +0x([0-9A-F_]+)$",
    "libc/include/nice.h": r"^#define NICE_(FG|BG)_(\w+) 0x([0-9A-F_]+)u$",
    "nice.zig": r"^pub const (fg|bg)_(\w+): u32 = 0x([0-9A-F_]+);$",
    "nice.rs": r"^pub const (FG|BG)_(\w+): u32 = 0x([0-9A-F_]+);$",
}

# The blank of the screen in each file, which must be white on black,
# without the underline of DEVICES.md §1.1.
BLANKS = {
    "lib.nasm": "__nice.blank    .EQU    0x000FFE20      ; a blank in white on black (DEVICES.md §1.1, §1.4)",
    "libc/include/nice.h": "#define NICE_SCREEN_BLANK ((NICE_FG_WHITE & ~NICE_ATTR_UNDERLINE) | NICE_BG_BLACK | ' ')",
    "nice.zig": "pub const screen_blank: u32 = fg_white & ~attr_underline | bg_black | ' ';",
    "nice.rs": "pub const SCREEN_BLANK: u32 = FG_WHITE & !ATTR_UNDERLINE | BG_BLACK | ' ' as u32;",
}

# The attributes of DEVICES.md §1.1, and the pattern of a line of one in
# each file.
ATTRS = {"UNDERLINE": 0x00000100, "BLINK": 0x00100000, "MASK": 0x00100100}
ATTR_FILES = {
    "colors.nasm": r"^NICE_ATTR_(\w+) +\.EQU +0x([0-9A-F_]+)$",
    "libc/include/nice.h": r"^#define NICE_ATTR_(\w+) 0x([0-9A-F_]+)u$",
    "nice.zig": r"^pub const attr_(\w+): u32 = 0x([0-9A-F_]+);$",
    "nice.rs": r"^pub const ATTR_(\w+): u32 = 0x([0-9A-F_]+);$",
}


# The table of the 16 colors of nice_palette_hires in each file: its first
# line. Its words are the next 16 of six hex digits.
TABLES = {"lib.nasm": "__nice.colors16\n", "libc/src/nice.c": "colors16[16] = {\n"}


# The names of the screen's mode word, of its modes, of the sizes in
# pixels and in words, of the palettes, of the frame counter, of the
# sprites, of the keys held down and their IDs, and of the joysticks and
# their bits, with their values
# (DEVICES.md §1.10-§1.13, §13, §14), and the
# pattern of a name's line in each file. Zig names them in lower case.
MODE = {"SCREEN_MODE": 0xFFFFFF87, "MODE_TEXT": 0, "MODE_CHUNKY": 1,
        "PIXEL_COLS": 160, "PIXEL_ROWS": 128, "MODE_BITMAP": 2,
        "BITMAP_COLS": 320, "BITMAP_ROWS": 256, "BITMAP_WORDS": 20480,
        "MODE_HIRES": 3, "HIRES_COLS": 640, "HIRES_ROWS": 512, "HIRES_WORDS": 40960,
        "MODE_ROW_PALETTES": 0x400, "ROW_PALETTES": 0xFFFD3000,
        "PALETTE": 0xFFFD2000, "FRAMES": 0xFFFFFF10, "MODE_SPRITES": 0x100,
        "MODE_ATTRS": 0x200,
        "SPRITES": 0xFFFD0000, "SPRITE_PALETTES": 0xFFFD1000,
        "SPRITE_BITMAPS": 0xFFFD4000, "SPRITE_SHOW": 0x80000000,
        "SPRITE_MIRROR_X": 0x100, "SPRITE_MIRROR_Y": 0x200, "SPRITE_MAGNIFY_X": 0x400,
        "SPRITE_MAGNIFY_Y": 0x800, "SPRITE_BEHIND": 0x1000, "SPRITE_8BIT": 0x2000,
        "SPRITE_WIDTH": 1 << 14, "SPRITE_HEIGHT": 1 << 21, "SPRITE_ROW_COLS": 2048,
        "SPRITE_COUNT": 128, "SPRITE_SIZE": 32, "SPRITE_BITMAP_WORDS": 128,
        "SPRITE_COLS": 640, "SPRITE_ROWS": 512,
        "KEYS": 0xFFFC0000, "KEYS_SIGNATURE": 0xFFFC0008, "KEYS_ID": 0x4B455953,
        "KEY_A": 0x04, "KEY_1": 0x1E, "KEY_0": 0x27, "KEY_RETURN": 0x28,
        "KEY_ESC": 0x29, "KEY_SPACE": 0x2C, "KEY_RIGHT": 0x4F, "KEY_LEFT": 0x50,
        "KEY_DOWN": 0x51, "KEY_UP": 0x52, "KEY_LCTRL": 0xE0, "KEY_LSHIFT": 0xE1,
        "KEY_RSHIFT": 0xE5,
        "JOYS": 0xFFFC0010, "JOYS_SIGNATURE": 0xFFFC0012, "JOYS_ID": 0x4A4F5953,
        "JOY_UP": 1, "JOY_DOWN": 2, "JOY_LEFT": 4, "JOY_RIGHT": 8, "JOY_FIRE": 16}
MODE_FILES = {
    "devices.nasm": r"^NICE_(\w+) +\.EQU +(0x[0-9A-F]+|\d+)$",
    "libc/include/nice.h": r"^#define NICE_(\w+) (0x[0-9A-F]+|\d+)u?$",
    "nice.zig": r"^pub const (\w+)(?:: u32)? = (0x[0-9A-F_]+|\d+);$",
    "nice.rs": r"^pub const (\w+): u32 = (0x[0-9A-F_]+|\d+);$",
}


def mode_problems(path: str, pattern: str) -> List[str]:
    """What is wrong with the names of MODE in a file."""
    found: Dict[str, int] = {}
    with open(os.path.join(RUNTIME, path), encoding="utf-8") as f:
        for line in f:
            m = re.match(pattern, line.rstrip("\n"))
            if m and m.group(1).upper() in MODE:
                found[m.group(1).upper()] = int(m.group(2).replace("_", ""), 0)
    return [f"{path}: {name} is {'missing' if name not in found else hex(found[name])},"
            f" and DEVICES.md has {value:#x}"
            for name, value in MODE.items() if found.get(name) != value]


def colors(path: str, pattern: str) -> Dict[str, int]:
    """The colors of a file, by kind and name, such as FG_WHITE."""
    out: Dict[str, int] = {}
    with open(os.path.join(RUNTIME, path), encoding="utf-8") as f:
        for line in f:
            m = re.match(pattern, line.rstrip("\n"))
            if m:
                out[f"{m.group(1).upper()}_{m.group(2).upper()}"] = int(m.group(3).replace("_", ""), 16)
    return out


def table_problems(path: str, first_line: str, want: List[int]) -> List[str]:
    """What is wrong with the 16 colors of nice_palette_hires in a file."""
    with open(os.path.join(RUNTIME, path), encoding="utf-8") as f:
        after = f.read().partition(first_line)[2]
    found = [int(w, 16) for w in re.findall(r"0x([0-9A-F]{6})\b", after)[:16]]
    return [f"{path}: color {i} of nice_palette_hires is {hexa(f)}, not {hexa(w)}"
            for i, (f, w) in enumerate(zip_longest(found, want)) if f != w]


def hexa(value: Optional[int]) -> str:
    return "missing" if value is None else f"0x{value:08X}"


def main() -> None:
    problems = []
    first = None
    for path, pattern in FILES.items():
        found = colors(path, pattern)
        if not found:
            problems.append(f"{path}: no colors")
            continue
        if first is None:
            first = (path, found)
        elif found != first[1]:
            for name in sorted(set(found) | set(first[1])):
                if found.get(name) != first[1].get(name):
                    problems.append(f"{path}: {name} is {hexa(found.get(name))}, in {first[0]}"
                                    f" {hexa(first[1].get(name))}")
    if first is not None:
        path, found = first
        for name, value in sorted(found.items()):
            kind, color = name.split("_", 1)
            fg, bg = found.get("FG_" + color), found.get("BG_" + color)
            if fg is None or bg is None:
                problems.append(f"{path}: {color} has no {'FG' if fg is None else 'BG'}")
            elif kind == "FG" and (fg & ~0x000FFF00 or bg != fg << 12):
                problems.append(f"{path}: FG_{color} 0x{fg:08X} and BG_{color} 0x{bg:08X}"
                                " are not one color in bits 19..8 and 31..20")
        if found.get("FG_WHITE") != 0x000FFF00 or found.get("BG_BLACK") != 0:
            problems.append(f"{path}: white on black is not 0x000FFF00")
        # Python keeps the order of the lines, the order of the colors.
        nibbles = [bg >> 20 for name, bg in found.items() if name.startswith("BG_")]
        want = [((n >> 8) << 16 | (n >> 4 & 0xF) << 8 | (n & 0xF)) * 0x11 for n in nibbles] + [0xFF8800]
        for path, first_line in TABLES.items():
            problems += table_problems(path, first_line, want)
    for path, line in BLANKS.items():
        with open(os.path.join(RUNTIME, path), encoding="utf-8") as f:
            if line not in f.read().splitlines():
                problems.append(f"{path}: the blank is not {line}")
    for path, pattern in ATTR_FILES.items():
        with open(os.path.join(RUNTIME, path), encoding="utf-8") as f:
            found_attrs = {m.group(1).upper(): int(m.group(2).replace("_", ""), 16)
                           for m in (re.match(pattern, line.rstrip("\n")) for line in f) if m}
        if found_attrs != ATTRS:
            problems.append(f"{path}: the attributes are {found_attrs}, not {ATTRS}")
    for path, pattern in MODE_FILES.items():
        problems += mode_problems(path, pattern)
    for p in problems:
        print("  " + p)
    n = len(first[1]) // 2 if first else 0
    print(f"{'FAIL' if problems else 'PASS'} colors.py ({n} colors in {len(FILES)} files,"
          f" and the {len(MODE)} names of the devices in {len(MODE_FILES)})")
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()
