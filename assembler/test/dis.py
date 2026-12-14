#!/usr/bin/env python3
"""Tests for nicedis.

- The round trip: every .bin file of the repository is disassembled and
  reassembled to the same words, without symbols and, where its .nasm file
  gives them, with them. Every listing is in the layout of nicefmt.
- LISTINGS: hand-checked listings, of count.bin and of disedge.bin, which
  has the cases no assembled program has.
- API: disassemble(), as other tools import it.
- ERRORS: bad input files and command lines."""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
from typing import Dict, List, Optional, Tuple

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
NICEASM = os.path.join(HERE, "..", "niceasm.py")
NICEDIS = os.path.join(HERE, "..", "nicedis.py")
sys.path.insert(0, os.path.join(HERE, ".."))

import nicedis  # noqa: E402
import nicefmt  # noqa: E402

# (.bin, .sym or None, options, expected listing), paths relative to HERE
LISTINGS: List[Tuple[str, Optional[str], List[str], str]] = [
    ("count.bin", "count.nasm", [], "count.lst"),
    ("disedge.bin", "disedge.sym", [], "disedge.lst"),
]

# (words at 0.., symbols, expected result of disassemble(0, ...))
API: List[Tuple[List[Optional[int]], Dict[int, str], Tuple[str, int]]] = [
    ([0x00005800, 0x10], {0x10: "foo::bar"}, ("MOVE R1, foo::bar", 2)),
    ([0x00005800, 0x02], {0x02: "low"}, ("MOVE R1, 0x2", 2)),
    ([0x08005830, 0x10, 0x10], {0x10: "x"}, ("SHL R1, x, 0x10", 3)),
    ([0xB003D800, 0x04], {}, ("?!Z MOVE R15, 0x4", 2)),
    ([0x8C000000], {}, ("?!1 HALT", 1)),
    # The conditions of SR bits 30 and 31, SEL 110 and 111 (#162)
    ([0x6C000000], {}, ("?F0 HALT", 1)),
    ([0xFC000000], {}, ("?!F1 HALT", 1)),
    # RTI, INT 33, and WAIT of before #162 are reserved control words
    ([0x0C200000], {}, (".DAT 0x0c200000 ; reserved control word", 1)),
    ([0x0C400021], {}, (".DAT 0x0c400021 ; reserved control word", 1)),
    ([0x3C600000], {}, (".DAT 0x3c600000 ; reserved control word", 1)),
    ([0x0CE00000], {}, (".DAT 0x0ce00000 ; reserved control word", 1)),
    ([0x0FE00000], {}, (".DAT 0x0fe00000 ; reserved control word", 1)),
    ([0x0C600001], {}, (".DAT 0x0c600001 ; reserved control word", 1)),
    ([0x00005800, None], {}, (".DAT 0x00005800 ; MOVE R1, ? (cut off)", 1)),
    ([0x00004130, 0x05], {}, (".DAT 0x00004130, 0x00000005 ; MOVE R1, R2 (s1: 0x5)", 2)),
    ([0x5 << 21 | 0x01 << 14 | 0x12 << 7], {}, ("DEC R1, --R2", 1)),
    ([0x00000000 | 0x11 << 14 | 0x5D << 7], {}, ("MOVE R1--, @--R13", 1)),
    # The one-word JMP, JMPR, and CALL (#192): commands 4, 5, and 6, with
    # the target 1 + the distance of bits 20..0, signed
    ([0x0C800000], {}, ("JMP 0x1", 1)),
    ([0xBCBFFFFF], {}, ("?!Z JMPR 0x0", 1)),
    ([0x0CA00011], {0x12: "loop"}, ("JMPR loop", 1)),
    ([0x0CC0000F], {0x10: "sub"}, ("CALL sub", 1)),
    ([0x3CDFFFFE], {}, ("?Z CALL 0xffffffff", 1)),
    ([0x0C8FFFFF], {}, ("JMP 0x100000", 1)),
    # A target is an address, so a label below 16 names it, where the 3
    # of a constant word stays a number
    ([0x0CC00002], {0x03: "fn"}, ("CALL fn", 1)),
    ([0x3C9FFFFF], {0x00: "top"}, ("?Z JMP top", 1)),
    ([0x00005800, 0x03], {0x03: "fn"}, ("MOVE R1, 0x3", 2)),
    ([0x0C900000], {}, ("JMP 0xfff00001", 1)),
    # ADD R15, R15, c is an ADD: JMPR is one word now
    ([0xB063C7B0, 0xFFFFFFFE], {}, ("?!Z ADD R15, R15, 0xfffffffe", 2)),
    ([0x0063C7B0, None], {}, (".DAT 0x0063c7b0 ; ADD R15, R15, ? (cut off)", 1)),
    ([0x0263C7B0, 0x01], {}, ("ADD[M] R15, R15, 0x1", 2)),
    ([0x0063D80F, 0x01], {}, ("ADD R15, 0x1, R15", 2)),
    ([0x0063C781], {}, ("ADD R15, R15, R1", 1)),
    # The quick instructions (#252), each as the long one, in one word. The
    # words are those of quick.nasm.
    ([0x0D020005], {}, ("MOVE R1, 0x5", 1)),
    ([0x0D0200FF], {0xFF: "x"}, ("MOVE R1, x", 1)),
    ([0x0D220005], {}, ("SUB[M] R0, R1, 0x5", 1)),
    ([0x3D420005], {}, ("?Z MOVE @0x5, R1", 1)),
    ([0x0D63FF02], {}, ("MOVE R1, @0xffffff02", 1)),
    ([0x0D820005], {}, ("MOVE[M] R1, @0x5", 1)),
    ([0x0DA20005], {}, ("AND[M] R0, R1, 0x5", 1)),
    ([0x0E025FFB], {}, ("ADD R1, R2, 0xfffffffb", 1)),
    ([0x0E224005], {}, ("AND R1, R2, 0x5", 1)),
    ([0x0E5DE005], {}, ("MOVE @0x5[R15], R14", 1)),
    ([0x0E624005], {}, ("MOVE R1, @0x5[R2]", 1)),
    ([0x0E825FFF], {0xFF: "x"}, ("BPR[M] R1, R2, 0xff", 1)),
    # Those that niceasm writes as another word: Rx = R15, and Ry = R0
    ([0x0D1E0005], {}, (".DAT 0x0d1e0005 ; MOVE R15, 0x5 (quick)", 1)),
    ([0x0E620005], {}, (".DAT 0x0e620005 ; MOVE R1, @0x5 (quick)", 1)),
    # The commands around them are reserved
    ([0x0DC00000], {}, (".DAT 0x0dc00000 ; reserved control word", 1)),
    ([0x0DE00000], {}, (".DAT 0x0de00000 ; reserved control word", 1)),
    ([0x0EA00000], {}, (".DAT 0x0ea00000 ; reserved control word", 1)),
]

# (.bin text, .sym text or None, options, expected stderr, exit status)
ERRORS: List[Tuple[str, Optional[str], List[str], str, int]] = [
    ("0 1\nx\n", None, [], "x.bin:2: error: expected an address and a word in hex", 1),
    ("0x0 1\n", None, [], "x.bin:1: error: expected an address and a word in hex", 1),
    ("0 1\n00000000 2\n", None, [], "x.bin:2: error: address 0x00000000 appears twice", 1),
    ("\n\n", None, [], "x.bin: error: no words", 1),
    ("0 0\n", "\nstart\n", [], "x.sym:2: error: expected a hex address and a name", 1),
    ("0 0\n", "000000000 start\n", [], "x.sym:1: error: expected a hex address and a name", 1),
    ("0 0\n", "0x0 start\n", [], "x.sym:1: error: expected a hex address and a name", 1),
    ("0 0\n", None, ["--start", "x"], "error: argument --start: bad address 'x'", 2),
    ("0 0\n", None, ["--start", "0b1"], "error: argument --start: bad address '0b1'", 2),
    ("0 0\n", None, ["--start", "-1"], "error: argument --start: bad address '-1'", 2),
    ("0 0\n", None, ["--start", "0x100000000"],
     "error: argument --start: address '0x100000000' is out of range", 2),
    ("0 0\n", None, ["--end", "0x100000001"], "error: argument --end: address '0x100000001' is out of range", 2),
    ("0 0\n", None, ["--start", "5", "--end", "5"], "error: --start must be below --end", 2),
]


def run(args: List[str]) -> "subprocess.CompletedProcess[str]":
    return subprocess.run([sys.executable] + args, capture_output=True, text=True,
                          encoding="latin-1")


def round_trip(path: str, sym: Optional[str], d: str) -> Optional[str]:
    """Disassembles and reassembles path. Returns an error, or None."""
    r = run([NICEDIS, path] + (["--symbols", sym] if sym else []))
    if r.returncode:
        return f"nicedis failed: {r.stderr.strip()}"
    if nicefmt.format_source(r.stdout) != r.stdout:
        return "the listing is not in the layout"
    src, out = os.path.join(d, "x.nasm"), os.path.join(d, "x.bin")
    with open(src, "w", encoding="latin-1") as f:
        f.write(r.stdout)
    r = run([NICEASM, "-o", out, src])
    if r.returncode:
        return f"niceasm failed: {r.stderr.strip()}"
    if nicedis.read_bin(out) != nicedis.read_bin(path):
        return "the words differ"
    return None


def symbols_of(path: str, d: str) -> Optional[str]:
    """The symbols file of path: its .sym, or one from its .nasm if that
    assembles to the same words, with --long or without."""
    base = os.path.splitext(path)[0]
    if os.path.exists(base + ".sym"):
        return base + ".sym"
    if not os.path.exists(base + ".nasm"):
        return None
    sym, out = os.path.join(d, "s.sym"), os.path.join(d, "s.bin")
    for opts in [], ["--long"]:
        r = run([NICEASM, "-o", out, "--symbols", sym, base + ".nasm"] + opts)
        if not r.returncode and nicedis.read_bin(out) == nicedis.read_bin(path):
            return sym
    return None


def bin_files() -> List[str]:
    """The tracked .bin files, or outside a checkout those of the tree but for
    the build directories. In a checkout, the files that the tests of other
    directories write and remove while make test runs in parallel stay out."""
    if os.path.isdir(os.path.join(ROOT, ".git")):
        return subprocess.run(["git", "ls-files", "*.bin"], cwd=ROOT, capture_output=True,
                              text=True, check=True).stdout.split()
    skip = {"build", "zig-out", ".zig-cache"}
    files = []
    for top, dirs, names in os.walk(ROOT):
        dirs[:] = sorted(n for n in dirs if n not in skip)
        files += [os.path.relpath(os.path.join(top, n), ROOT) for n in sorted(names) if n.endswith(".bin")]
    return files


def main() -> None:
    failed = 0
    files = bin_files()
    with tempfile.TemporaryDirectory() as d:
        n_sym = 0
        for name in files:
            path = os.path.join(ROOT, name)
            sym = symbols_of(path, d)
            n_sym += sym is not None
            for s in [None] + ([sym] if sym else []):
                err = round_trip(path, s, d)
                if err:
                    print(f"FAIL round trip of {name}{' with symbols' if s else ''}: {err}")
                    failed += 1
        print(f"PASS round trip of {len(files)} .bin files, {n_sym} also with symbols")

        for b, s, opts, want in LISTINGS:
            sym = None
            if s is not None and s.endswith(".nasm"):
                sym = os.path.join(d, "l.sym")
                run([NICEASM, "--long", "-o", os.path.join(d, "l.bin"), "--symbols", sym,
                     os.path.join(HERE, s)])
            elif s is not None:
                sym = os.path.join(HERE, s)
            r = run([NICEDIS, os.path.join(HERE, b)] + (["--symbols", sym] if sym else []) + opts)
            with open(os.path.join(HERE, want), encoding="latin-1") as f:
                expected = f.read()
            if r.returncode or r.stdout != expected:
                print(f"FAIL listing of {b}: {r.stderr.strip()}")
                print("".join(f"  {line}\n" for line in r.stdout.splitlines()))
                failed += 1
        print(f"PASS {len(LISTINGS)} listings")

        # The range of --start and --end, with a label outside it.
        r = run([NICEDIS, os.path.join(HERE, "disedge.bin"), "--symbols",
                 os.path.join(HERE, "disedge.sym"), "--start", "0x15", "--end", "0x17"])
        want = ("far             .EQU    0x00000040\n"
                "                .ORG    0x00000015\n"
                "                MOVE[L] R1, far         ; far = 0x00000040\n")
        if r.stdout != want:
            print(f"FAIL --start and --end:\n{r.stdout}")
            failed += 1
        # The same in decimal, where 021 is 21, not octal.
        r = run([NICEDIS, os.path.join(HERE, "disedge.bin"), "--symbols",
                 os.path.join(HERE, "disedge.sym"), "--start", "021", "--end", "23"])
        if r.stdout != want:
            print(f"FAIL decimal --start and --end:\n{r.stdout}")
            failed += 1
        # A symbols file as niceemu takes it: blank lines, short hex, tabs,
        # and spaces around a line.
        sym = os.path.join(d, "lenient.sym")
        with open(sym, "w") as f:
            f.write("\n  40\tfar \r\n\n")
        r = run([NICEDIS, os.path.join(HERE, "disedge.bin"), "--symbols", sym,
                 "--start", "0x15", "--end", "0x17"])
        if r.stdout != want:
            print(f"FAIL a lenient symbols file:\n{r.stdout}")
            failed += 1

        # A target below 16 has its label, and a constant below 16 has
        # none: CALL fn, two HALTs, fn's RET at 3, JMP fn and JMP far at 4
        # and 5, and MOVE R1, 3.
        path, sym = os.path.join(d, "low.bin"), os.path.join(d, "low.sym")
        with open(path, "w") as f:
            f.write("0 0cc00002\n1 0c000000\n2 0c000000\n3 0003f680\n"
                    "4 0c9ffffe\n5 0c9ffffe\n6 00005800\n7 00000003\n")
        with open(sym, "w") as f:
            f.write("00000003 fn\n00000004 far\n")
        r = run([NICEDIS, path, "--symbols", sym])
        want = ("                CALL    fn              ; fn = 0x00000003\n"
                "                HALT\n"
                "                HALT\n"
                "fn              MOVE    R15, @R13++\n"
                "far             JMP     fn              ; fn = 0x00000003\n"
                "                JMP     far             ; far = 0x00000004\n"
                "                MOVE[L] R1, 0x3\n")
        if r.stdout != want:
            print(f"FAIL a target below 16:\n{r.stdout}")
            failed += 1
        else:
            print("PASS a target below 16 has its label")

        # Quick and long instructions with a label (#252). At 0, MOVE R1,
        # 0x20 is quick, so it keeps its number, with the label in the
        # comment. At 1 it is long and lab is defined below, so it needs no
        # [L]. At 3 it has no label, and at 7 one that only an .EQU defines,
        # so it needs one too, where the MOVE[M] at 5 has no quick form.
        path, sym = os.path.join(d, "ql.bin"), os.path.join(d, "ql.sym")
        with open(path, "w") as f:
            f.write("0 0d020020\n1 00005800\n2 20\n3 00005800\n4 21\n5 02005800\n6 22\n"
                    "7 00005800\n8 30\n20 0c000000\n")
        with open(sym, "w") as f:
            f.write("00000020 lab\n00000030 out\n")
        r = run([NICEDIS, path, "--symbols", sym])
        want = ("out             .EQU    0x00000030\n"
                "                MOVE    R1, 0x20        ; lab = 0x00000020\n"
                "                MOVE    R1, lab         ; lab = 0x00000020\n"
                "                MOVE[L] R1, 0x21\n"
                "                MOVE[M] R1, 0x22\n"
                "                MOVE[L] R1, out         ; out = 0x00000030\n"
                "                .ORG    0x00000020\n"
                "lab             HALT\n")
        err = round_trip(path, sym, d) or round_trip(path, None, d)
        if r.stdout != want or err:
            print(f"FAIL quick and long instructions with a label: {err}\n{r.stdout}")
            failed += 1
        else:
            print("PASS quick and long instructions with a label")

        # A file padded by .ALIGN (#234) comes back the same: its word of 0
        # is MOVE R0, R0, and the label after it keeps its address.
        src, path, sym = (os.path.join(d, f"pad.{e}") for e in ("nasm", "bin", "sym"))
        with open(src, "w") as f:
            f.write("                HALT\n                .ALIGN  2\nentry           RET\n")
        run([NICEASM, "-o", path, "--symbols", sym, src])
        r = run([NICEDIS, path, "--symbols", sym])
        want = ("                HALT\n"
                "                MOVE    R0, R0\n"
                "entry           MOVE    R15, @R13++\n")
        err = round_trip(path, sym, d)
        if r.stdout != want or err:
            print(f"FAIL a padded file: {err}\n{r.stdout}")
            failed += 1
        else:
            print("PASS a padded file comes back the same")

        for words, syms, result in API:
            got = nicedis.disassemble(0, lambda a: words[a] if a < len(words) else None, syms)
            if got != result:
                print(f"FAIL disassemble of {words}: got {got}, want {result}")
                failed += 1
        print(f"PASS {len(API)} calls of disassemble()")

        for text, sym_text, opts, msg, status in ERRORS:
            path, sym = os.path.join(d, "x.bin"), os.path.join(d, "x.sym")
            with open(path, "w") as f:
                f.write(text)
            if sym_text is not None:
                with open(sym, "w") as f:
                    f.write(sym_text)
            r = run([NICEDIS, path] + (["--symbols", sym] if sym_text is not None else []) + opts)
            err = r.stderr.replace(d + os.sep, "")
            if r.returncode != status or msg not in err or r.stdout:
                print(f"FAIL {text!r} {opts}: status {r.returncode}, {err.strip()!r}")
                failed += 1
        r = run([NICEDIS, os.path.join(d, "none.bin")])
        if r.returncode != 1 or "none.bin: No such file or directory" not in r.stderr:
            print(f"FAIL a missing file: status {r.returncode}, {r.stderr.strip()!r}")
            failed += 1
        print(f"PASS {len(ERRORS) + 1} errors")

    if failed:
        print(f"{failed} failed")
        sys.exit(1)


if __name__ == "__main__":
    main()
