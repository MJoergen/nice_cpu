#!/usr/bin/env python3
"""Runs a test program in its quick form against the .expected file of its
long form.

Usage: quickrun.py EMU PROGRAM.nasm EXPECTED [OPTION...]

The tests of runtime/ derive each address in their comments by hand, with a
word for each constant, so make test runs them as niceasm --long writes them.
A program that uses the library has the quick instructions (ISA.md 5.4),
which are fewer words. This runs the same program so, with the same options
of niceemu, and leaves it in PROGRAM.bin. Every address of the program, in
an option -d, in a register, in PC, and in a dump, is then the one of the
same source line in the other form. This script assembles both forms to know
them, and compares the output with EXPECTED, where a value may differ only
by that. The number of steps may differ too, as the words of .ALIGN that run
as NOPs are others.

EXPECTED ends with "exit N", the exit status.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assembler"))

import niceasm  # noqa: E402

DUMP = re.compile(r"0x[0-9a-fA-F]+(?=:)")
WORD = re.compile(r"\b[0-9a-f]{8}\b")


class Layout(niceasm.Assembler):
    """Records the address and the size of the words of each line."""

    def __init__(self, long: bool) -> None:
        super().__init__(long)
        self.at: dict[int, tuple[int, int]] = {}

    def line(self, text: str, line_no: int) -> None:
        start = self.pc
        super().line(text, line_no)
        if self.pass_no == 2 and self.pc != start and ".ORG" not in text.upper():
            self.at[line_no] = (start, self.pc - start)


def address_map(path: str) -> dict[int, set[int]]:
    """For each address of the long form, the addresses in the quick form
    that it may be: the same word of the same line, or the one after it."""
    with open(path, encoding="latin-1") as f:
        lines = f.readlines()
    forms = []
    for long in (True, False):
        form = Layout(long)
        errors = form.run(lines, path)
        if errors:
            sys.exit("\n".join(errors))
        forms.append(form.at)
    to: dict[int, set[int]] = {}
    for n, (start, size) in forms[0].items():
        if n in forms[1]:
            start2, size2 = forms[1][n]
            to.setdefault(start, set()).add(start2)
            to.setdefault(start + size, set()).add(start2 + size2)
            if size == size2:
                for i in range(size):
                    to.setdefault(start + i, set()).add(start2 + i)
    return to


def same(want: str, got: str, to: dict[int, set[int]]) -> bool:
    """Whether a line of the output is the expected one but for the
    addresses and the number of steps."""
    want, got = (re.sub(r"after \d+ steps", "after N steps", s) for s in (want, got))
    if WORD.sub("", want) != WORD.sub("", got):
        return False
    return all(w == g or int(g, 16) in to.get(int(w, 16), set())
               for w, g in zip(WORD.findall(want), WORD.findall(got)))


def main() -> None:
    emu, source, expected, *opts = sys.argv[1:]
    to = address_map(source)

    def moved(m: re.Match[str]) -> str:
        """The address of a dump, which is the start of a line, or is no
        address of the program."""
        at = to.get(int(m.group(), 16))
        return hex(max(at)) if at else m.group()

    program = os.path.splitext(source)[0] + ".bin"
    subprocess.run([sys.executable, niceasm.__file__, "-o", program, source], check=True)
    p = subprocess.run([emu, *(DUMP.sub(moved, o) for o in opts), program], capture_output=True)
    got = (p.stdout.decode("latin-1") + f"exit {p.returncode}\n").splitlines()
    with open(expected, encoding="latin-1") as f:
        want = f.read().splitlines()
    name = os.path.splitext(os.path.basename(expected))[0]
    wrong = [(w, g) for w, g in zip(want, got) if not same(w, g, to)]
    if wrong or len(want) != len(got):
        print(f"FAIL {name} in the quick form")
        for w, g in wrong:
            print(f"< {w}\n> {g}")
        if len(want) != len(got):
            print(f"{len(want)} lines expected, got {len(got)}")
        sys.exit(1)
    print(f"PASS {name} in the quick form")


if __name__ == "__main__":
    main()
