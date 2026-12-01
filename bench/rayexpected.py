#!/usr/bin/env python3
"""The expected hashes of the frames of ray.c, computed in Python.

    ./rayexpected.py [--frames N] [--step S]         print the hash of each frame
    ./rayexpected.py [--frames N] [--step S] OUT...  fail unless each output's
                                                     frames have these hashes

Frame F is view F * S, 16 unless --step says otherwise, as in ray.c.

The raycaster is written again here from its description in ray.c, with
C's division, which truncates toward zero, so that a wrong result in the
C is caught. An output must have exactly the lines "frame F: ..., hash H"
for F from 0 to N - 1, and the line of the average after them.
"""

import argparse
import re
import sys
from typing import List

W = 320
H = 256
TEX = 32
FOV = 10813
MAP = [
    "1111111111111111",
    "1000000000000002",
    "1000000000000002",
    "1003000000040002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1000000000000002",
    "1004000000030002",
    "1000000000000002",
    "1000000000000002",
    "3333333333333332",
]


def cdiv(a: int, b: int) -> int:
    """C's integer division, which truncates toward zero."""
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q


def sine(a: int) -> int:
    """sin(2πa/1024) in Q14 by Bhaskara I's approximation."""
    h = a & 511
    p = h * (512 - h)
    s = (p << 16) // (327680 - p)
    return -s if a & 512 else s


def texel(t: int, u: int, v: int) -> int:
    """The color of RGB 3-3-2 of texel (u, v) of wall kind t, 0 to 3."""
    if t == 0:  # bricks of 16 by 8, each row shifted by 8, in mortar
        return 0x92 if v % 8 == 0 or (u + (v // 8 % 2) * 8) % 16 == 0 else 0xC4
    if t == 1:  # stripes of 4
        return 0x1C if u // 4 % 2 else 0xF8
    if t == 2:  # a checker of 8
        return 0x03 if (u // 8 + v // 8) % 2 else 0xFF
    return (((u ^ v) << 3) & 0xE0) | 0x13


def dark(c: int) -> int:
    """Half the brightness of each channel."""
    return (c >> 1) & 0x6D


SIN = [sine(a) for a in range(1024)]
CAMX = [cdiv((2 * x - W) << 14, W) for x in range(W)]


def sky(y: int) -> int:
    """The color of row y of the ceiling or the floor."""
    if y < H // 2:
        return 0x02 | (y >> 5) << 2
    level = (y - H // 2) >> 5
    return level << 5 | level << 2 | level >> 1


def column(px: int, py: int, dx: int, dy: int, x: int) -> List[int]:
    """The colors of column x, top to bottom."""
    planex = (-dy * FOV) >> 14
    planey = (dx * FOV) >> 14
    rx = dx + ((planex * CAMX[x]) >> 14)
    ry = dy + ((planey * CAMX[x]) >> 14)
    deltax = 1 << 24 if abs(rx) < 64 else (1 << 30) // abs(rx)
    deltay = 1 << 24 if abs(ry) < 64 else (1 << 30) // abs(ry)
    mx, my = px >> 16, py >> 16
    fx, fy = px & 0xFFFF, py & 0xFFFF
    stepx = -1 if rx < 0 else 1
    stepy = -1 if ry < 0 else 1
    sidex = (fx if rx < 0 else 0x10000 - fx) * deltax >> 16
    sidey = (fy if ry < 0 else 0x10000 - fy) * deltay >> 16
    while True:
        if sidex < sidey:
            sidex += deltax
            mx += stepx
            side = 0
        else:
            sidey += deltay
            my += stepy
            side = 1
        if MAP[my][mx] != "0":
            break
    perp = max(1 << 10, sidex - deltax if side == 0 else sidey - deltay)
    hit = py + (perp * ry >> 14) if side == 0 else px + (perp * rx >> 14)
    u = (hit & 0xFFFF) >> 11
    if (side == 0 and rx > 0) or (side == 1 and ry < 0):
        u = TEX - 1 - u
    kind = int(MAP[my][mx]) - 1
    height = cdiv(H << 16, perp)
    top = cdiv(H - height, 2)
    step = cdiv(TEX << 16, height)
    y0, y1 = max(0, top), min(H, top + height)
    out = [sky(y) for y in range(y0)]
    v = (y0 - top) * step
    for _ in range(y0, y1):
        c = texel(kind, u, (v >> 16) & (TEX - 1))
        out.append(dark(c) if side else c)
        v += step
    out += [sky(y) for y in range(y1, H)]
    return out


def frame_hash(g: int) -> int:
    """The FNV-1a hash of the words of view g, 4 pixels to a word."""
    b = g * 8
    px = (8 << 16) + (SIN[(b + 256) & 1023] << 3)
    py = (8 << 16) + (SIN[b & 1023] << 3)
    a = g * 16
    dx, dy = SIN[(a + 256) & 1023], SIN[a & 1023]
    cols = [column(px, py, dx, dy, x) for x in range(W)]
    h = 0x811C9DC5
    for y in range(H):
        for x in range(0, W, 4):
            word = cols[x][y] | cols[x + 1][y] << 8 | cols[x + 2][y] << 16 | cols[x + 3][y] << 24
            h = ((h ^ word) * 16777619) & 0xFFFFFFFF
    return h


def check(path: str, hashes: List[int]) -> bool:
    """Whether the output at path has the frames' hashes, in order."""
    with open(path) as f:
        lines = f.read().splitlines()
    got = [ln for ln in lines if ln.startswith("frame ")]
    want = [f"frame {i}: .*, hash {h:08X}$" for i, h in enumerate(hashes)]
    ok = len(got) == len(want) and all(re.fullmatch(w, g) for w, g in zip(want, got))
    ok = ok and any(ln.startswith("average: ") for ln in lines)
    print(f"{'PASS' if ok else 'FAIL'} ray: {len(hashes)} frames in {path}")
    if not ok:
        for i, h in enumerate(hashes):
            print(f"  frame {i}: hash {h:08X} expected")
    return ok


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", type=int, default=8)
    ap.add_argument("--step", type=int, default=16)
    ap.add_argument("out", nargs="*")
    args = ap.parse_args()
    hashes = [frame_hash(f * args.step) for f in range(args.frames)]
    if not args.out:
        for i, h in enumerate(hashes):
            print(f"frame {i}: hash {h:08X}")
        return 0
    return 0 if all([check(p, hashes) for p in args.out]) else 1


if __name__ == "__main__":
    sys.exit(main())
