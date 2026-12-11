#!/usr/bin/env python3
"""Check the words of RANDOM in test/random.expected (DEVICES.md §15).

With --step-time, niceemu's RANDOM is a function of the steps since the
emulator started and of the data reads of the step before the read, k:
SplitMix64's mixer of the seed + (16 * steps + k) * gamma, its low 32
bits, and 1 for 0 (`stepRandom` in src/cpu.zig). This script computes the
words from that definition, apart from the emulator, and checks the
table of test/random.nasm and the dump of the word in the expected
output, so that random.expected is not the emulator's output copied.
"""

import sys
from pathlib import Path

SEED = 0x4E49434552414E44  # "NICERAND"
GAMMA = 0x9E3779B97F4A7C15
MASK = (1 << 64) - 1


def word(steps: int, k: int) -> int:
    """The word of RANDOM read in step `steps` after `k` data reads."""
    z = (SEED + (16 * steps + k) * GAMMA) & MASK
    z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
    z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
    z ^= z >> 31
    return (z & 0xFFFFFFFF) or 1


def table() -> list[int]:
    """The words of 0x100-0x105 and the dump of RANDOM after the HALT,
    by the steps of test/random.nasm."""
    w0 = word(0, 0)
    return [
        w0,
        word(1, 0),
        word(2, 0) ^ word(2, 1),
        (w0 + word(3, 1)) & 0xFFFFFFFF,
        word(5, 0),
        word(10, 0),
        word(12, 0),
    ]


def dumped(text: str) -> list[int]:
    """The words of the dump lines of 0x100 and 0xffffff52."""
    words: list[int] = []
    for line in text.splitlines():
        if line.startswith("00000100:") or line.startswith("ffffff52:"):
            words += [int(w, 16) for w in line.split()[1:]]
    return words


def main() -> int:
    here = Path(__file__).parent
    fails = 0
    for name, want in (("random", table()), ("random_mem", [0, 0, 0, 0, 5, 5, 5])):
        got = dumped((here / f"{name}.expected").read_text())
        if got == want:
            print(f"PASS {name}.expected has the words of the definition")
        else:
            print(f"FAIL {name}.expected: {[hex(w) for w in got]}, "
                  f"the definition gives {[hex(w) for w in want]}")
            fails += 1
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
