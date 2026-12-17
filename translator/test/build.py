#!/usr/bin/env python3
"""Tests of nicebuild.py. It builds a program in each language whose compiler
is installed, runs it on the emulator, and checks the output, the trap
report, the files of --keep, and the .sym file of --symbols. A language
whose compiler is missing is skipped, and the PASS line says so. The
mistakes in the options need no compiler."""

from __future__ import annotations

import filecmp
import os
import re
import shutil
import subprocess
import sys
import tempfile
from typing import List, Optional, Tuple

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
NICEBUILD = os.path.join(HERE, "..", "nicebuild.py")
NICEASM = os.path.join(ROOT, "assembler", "niceasm.py")
NICEFMT = os.path.join(ROOT, "assembler", "nicefmt.py")
MONITOR = os.path.join(ROOT, "runtime", "test", "monitor.nasm")
NICEEMU = os.path.join(ROOT, "emulator", "zig-out", "bin", "niceemu")
LIBC_TEST = os.path.join(ROOT, "runtime", "libc", "test")

# Mistakes in the options, found before any compiler runs: (arguments,
# the message on stderr). The files need not exist.
ERRORS: List[Tuple[List[str], str]] = [
    (["prog.txt"], "nicebuild: prog.txt: unknown extension; expected .c, .zig, or .rs"),
    (["a.c", "b.zig"], "nicebuild: the inputs are in more than one language"),
    (["a.zig", "b.zig"], "nicebuild: zig takes one source file, the root of the program"),
    (["-I", "inc", "a.rs"], "nicebuild: -I and -D are for C only"),
    (["--stack", "0", "a.c"], "nicebuild: --stack must be positive, not 0"),
    (["--stack", "-5", "a.c"], "nicebuild: --stack must be positive, not -5"),
    (["--memory", "0", "a.c"], "nicebuild: --memory must be positive, not 0"),
    (["--asm", "missing.nasm", "a.c"], "nicebuild: missing.nasm: No such file or directory"),
    (["-o", "/nonexistent/x.bin", "a.c"], "nicebuild: /nonexistent/x.bin: No such file or directory"),
    (["--memory-bytes", "-4", "a.c"],
     "nicebuild: --memory-bytes must be auto or a number of bytes, not -4"),
    (["--memory-bytes", "16", "--memory-pages", "2", "a.c"],
     "nicebuild: --memory-bytes and --memory-pages do not go together: a memory reserved only"
     " in part cannot grow"),
    (["--ram", "0xFFFFF000", "--monitor", "a.c"],
     "nicebuild: --ram and --monitor do not go together: a monitor loads a program into RAM"),
    (["--ram", "0xFFFFF000", "--memory-pages", "2", "a.c"],
     "nicebuild: --ram and --memory-pages do not go together: the memory of code in a ROM"
     " cannot grow"),
    (["--export", "f", "a.c"], "nicebuild: --export needs --entries, whose table it adds a function to"),
    (["--entries", "0x9000", "a.c"],
     "nicebuild: --entries needs an --export for each function of its table"),
    (["--entries", "0x9000", "--export", "f", "--monitor", "a.c"],
     "nicebuild: --entries and --monitor do not go together: a program under a monitor has one"
     " entry, main"),
    (["--entries", "0x9000", "--export", "f", "--ram", "0xFFFFF000", "a.c"],
     "nicebuild: --entries and --ram do not go together: a host loads its routines into RAM"),
    (["--entries", "0x9000", "--export", "f", "--memory-pages", "2", "a.c"],
     "nicebuild: --entries and --memory-pages do not go together: the memory of routines is"
     " reserved only in part, and cannot grow"),
    (["--entries", "0x9000", "--export", "f", "--export", "g", "--export", "f", "a.c"],
     "nicebuild: --export f is given twice"),
    (["--entries", "0x9000", "--export", "_f", "a.c"],
     "nicebuild: --export _f: the name gets no label, as it starts with _ or is not a C identifier"),
    (["--entries", "0x9000", "--export", "2f", "a.c"],
     "nicebuild: --export 2f: the name gets no label, as it starts with _ or is not a C identifier"),
    (["--entries", "9000h", "--export", "f", "a.c"],
     "nicebuild: --entries must be an address, decimal or hex with 0x, up to 0xFFFFFFFF, not 9000h"),
    (["--entries", "0x100000000", "--export", "f", "a.c"],
     "nicebuild: --entries must be an address, decimal or hex with 0x, up to 0xFFFFFFFF, not"
     " 0x100000000"),
    (["--limit", "-1", "a.c"],
     "nicebuild: --limit must be an address, decimal or hex with 0x, up to 0xFFFFFFFF, not -1"),
    (["--limit", "0x8000", "--ram", "0xFFFFF000", "a.c"],
     "nicebuild: --limit and --ram do not go together: the words that code in a ROM writes end"
     " at ___wasm_ram_end"),
]

failed = 0


def fail(what: str, detail: str = "") -> None:
    global failed
    failed += 1
    print(f"FAIL build.py: {what}")
    if detail:
        print("    " + detail.rstrip().replace("\n", "\n    "))


def build(args: List[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, NICEBUILD] + args, capture_output=True, text=True)


def run(program: str, sym: Optional[str] = None,
        options: Optional[List[str]] = None) -> subprocess.CompletedProcess[str]:
    """Runs a .bin file on the emulator with no input, with its .sym file if
    given, and the emulator's options."""
    cmd = [NICEEMU] + (options or []) + (["--symbols", sym] if sym else []) + [program]
    return subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True)


def check_run(what: str, p: subprocess.CompletedProcess[str], status: int, lines: List[str]) -> None:
    """The run must exit with status and print each of the lines: one that
    starts with "~" is a regular expression that some line must match, and
    one that starts with "!" is a start that no line may have."""
    out = p.stdout.splitlines()
    problems = []
    if p.returncode != status:
        problems.append(f"exit status {p.returncode}, expected {status}")
    for line in lines:
        if line.startswith("!"):
            if any(o.startswith(line[1:]) for o in out):
                problems.append(f"unexpected '{line[1:]}'")
        elif line.startswith("~"):
            if not any(re.fullmatch(line[1:], o) for o in out):
                problems.append(f"no line like '{line[1:]}'")
        elif line not in out:
            problems.append(f"expected '{line}'")
    if p.stderr:
        problems.append(f"unexpected stderr: {p.stderr}")
    if problems:
        fail(what, "\n".join(problems) + "\noutput:\n" + p.stdout)


def unnamed(sym: str) -> List[str]:
    """The labels W.fN in a .sym file: functions that have no name."""
    with open(sym) as f:
        labels = [line.split()[1] for line in f if line.strip()]
    return [label for label in labels if re.fullmatch(r"W\.f\d+", label)]


def check_build(what: str, args: List[str], output: str) -> bool:
    """Builds with the arguments, which name the output, and says whether it
    worked. The output must come into being, and only then."""
    p = build(args)
    if p.returncode != 0 or not os.path.exists(output) or p.stderr:
        fail(what, f"exit status {p.returncode}\n{p.stdout}{p.stderr}")
        return False
    return True


def check_symbols(what: str, sym: str) -> None:
    """A .sym file of --symbols must name every function."""
    if not os.path.exists(sym):
        fail(what, f"no {sym}")
    elif unnamed(sym):
        fail(what, f"functions without a name in {sym}: {' '.join(unnamed(sym))}")


def test_c(tmp: str) -> None:
    """abort.c of the C library's tests prints "before" and traps with
    code 1. With the trap report and --symbols, the report names the trap
    and the emulator names the function; with --no-trap-report, the
    program halts with no report. --keep leaves the intermediate files.
    With --long, the .bin is that of niceasm --long on the joined file, not
    that of the default, and prints the same."""
    source = os.path.join(LIBC_TEST, "abort.c")
    out = os.path.join(tmp, "abort.bin")
    if check_build("C build", ["--symbols", "--keep", "-o", out, source], out):
        for ext in (".wasm", ".nasm", ".full.nasm"):
            if not os.path.exists(out[:-4] + ext):
                fail(f"--keep left no {os.path.basename(out[:-4] + ext)}")
        check_symbols("C --symbols", out[:-4] + ".sym")
        check_run("C with the trap report", run(out, out[:-4] + ".sym"), 2,
                  ["before", "~trap 1: unreachable at [0-9a-f]{8}", "At ___wasm_trap",
                   "Trap 1 (unreachable) at abort"])
    quiet = os.path.join(tmp, "quiet.bin")
    if check_build("C build without the trap report", ["--no-trap-report", "-o", quiet, source], quiet):
        if os.path.exists(quiet[:-4] + ".sym"):
            fail("a .sym file without --symbols")
        check_run("C without the trap report", run(quiet), 2, ["before", "!trap 1:"])
    long = os.path.join(tmp, "long.bin")
    if check_build("C build with --long", ["--long", "--keep", "-o", long, source], long):
        want = os.path.join(tmp, "want.bin")
        subprocess.run([sys.executable, NICEASM, "--long", "-o", want,
                        long[:-4] + ".full.nasm"], check=True)
        if not filecmp.cmp(long, want, shallow=False) or filecmp.cmp(long, out, shallow=False):
            fail("C with --long", "the program is not that of niceasm --long")
        check_run("C with --long", run(long), 2,
                  ["before", "~trap 1: unreachable at [0-9a-f]{8}", "!At abort"])


# A C program of two files, a header, a macro, a function in assembly, and a
# float, to build with the options that the other tests leave out.
MAIN_C = """#include <stdio.h>
#include "val.h"
extern int twice(int);
int helper(int);
int main(void) {
    volatile float f = 3;
    printf("%d %d %s %d\\n", twice(21), helper(SCALE), NAME, (int)(f * 1.5f));
    return 0;
}
"""
HELPER_C = "int helper(int x) { return x + 1; }\n"
TWICE_NASM = "_twice          ADD     R1, R1, R1\n                MOVE    R15, @R13++\n"


def test_c_options(tmp: str) -> None:
    """-D, -I, two C files, --asm, --stack, --memory, the float library,
    --no-mpu, and --memory-bytes give the same program; a compiler that fails, and an output
    file that cannot be written, the .sym file and the files of --keep among
    them, are reported, and leave the file alone."""
    src = os.path.join(tmp, "opts")
    os.makedirs(os.path.join(src, "inc"))
    for name, text in (("main.c", MAIN_C), ("helper.c", HELPER_C), ("twice.nasm", TWICE_NASM),
                       (os.path.join("inc", "val.h"), "#define SCALE 5\n")):
        with open(os.path.join(src, name), "w") as f:
            f.write(text)
    base = ["-I", os.path.join(src, "inc"), "-D", 'NAME="hi"', "--asm", os.path.join(src, "twice.nasm"),
            os.path.join(src, "main.c"), os.path.join(src, "helper.c")]
    for name, extra in (("default", []), ("big stack", ["--stack", "8192", "--memory", "131072"]),
                        ("no mpu", ["--no-mpu"]),
                        ("inline fpu", ["--inline-fpu"]),
                        ("trusted alignment", ["--no-bounds-checks", "--trust-alignment"]),
                        ("byte windows", ["--trust-alignment", "--byte-windows"]),
                        ("small memory", ["--memory-bytes", "auto"])):
        out = os.path.join(tmp, name.replace(" ", "_") + ".bin")
        if check_build("C options, " + name, ["-o", out] + extra + base, out):
            check_run("C options, " + name, run(out), 0, ["42 6 hi 4"])
    bad = os.path.join(src, "bad.c")
    with open(bad, "w") as f:
        f.write("int main(void) { return }\n")
    p = build(["-o", os.path.join(tmp, "bad.bin"), bad])
    if p.returncode != 1 or "nicebuild: clang failed with status 1" not in p.stderr.splitlines():
        fail("a C file that does not compile", f"exit status {p.returncode}\n{p.stderr}")
    if os.path.exists(os.path.join(tmp, "bad.bin")):
        fail("a .bin file of a C file that does not compile")
    # Root writes any file, so this is skipped for root.
    locked = os.path.join(tmp, "locked.bin")
    with open(locked, "w") as f:
        f.write("old\n")
    os.chmod(locked, 0o400)
    if os.geteuid() != 0:
        p = build(["-o", locked] + base)
        if p.returncode != 1 or p.stderr.splitlines() != [f"nicebuild: {locked}: Permission denied"]:
            fail("an output file that cannot be written", f"exit status {p.returncode}\n{p.stderr}")
        with open(locked) as f:
            if f.read() != "old\n":
                fail("an output file that cannot be written", "the file changed")
    os.chmod(locked, 0o600)
    # The .sym file and the files of --keep are output files too. One that is
    # there and cannot be written is found before the build, so no .bin is
    # written; one that is a directory is found when it is written.
    for ext, option in ((".sym", "--symbols"), (".full.nasm", "--keep")):
        stem = os.path.join(tmp, "locked" + option.replace("-", "_"))
        with open(stem + ext, "w") as f:
            f.write("old\n")
        os.chmod(stem + ext, 0o400)
        if os.geteuid() != 0:
            p = build(["-o", stem + ".bin", option] + base)
            if p.returncode != 1 or p.stderr.splitlines() != [f"nicebuild: {stem + ext}: Permission denied"]:
                fail(f"a {ext} file that cannot be written", f"exit status {p.returncode}\n{p.stderr}")
            if os.path.exists(stem + ".bin"):
                fail(f"a {ext} file that cannot be written", "a .bin file was written")
        os.chmod(stem + ext, 0o600)
        stem = os.path.join(tmp, "dir" + option.replace("-", "_"))
        os.mkdir(stem + ext)
        p = build(["-o", stem + ".bin", option] + base)
        if p.returncode != 1 or p.stderr.splitlines() != [f"nicebuild: {stem + ext}: Is a directory"]:
            fail(f"a {ext} file that is a directory", f"exit status {p.returncode}\n{p.stderr}")


# Deep recursion by tail calls: down(n) returns sp(), the SP less 1 in
# the hand-written routine, after n tail calls. With tail calls, the
# frames do not pile up, so down(0) and down(100000) see the same SP, and
# main returns 0. In C, down and its twin call each other, so that clang
# cannot make a loop of them.
SP_NASM = "_sp             MOVE    R1, R13\n                MOVE    R15, @R13++\n"
TAIL_C = """unsigned sp(void);
unsigned twin(unsigned n);

__attribute__((noinline)) unsigned down(unsigned n) {
    if (n == 0)
        return sp();
    [[clang::musttail]] return twin(n - 1);
}

__attribute__((noinline)) unsigned twin(unsigned n) {
    if (n == 0)
        return sp();
    [[clang::musttail]] return down(n - 1);
}

int main(void) { return down(0) != down(100000); }
"""
TAIL_ZIG = """extern fn sp() u32;

fn down(n: u32) u32 {
    if (n == 0) return sp();
    return @call(.always_tail, down, .{n - 1});
}

export fn main() i32 {
    return @intFromBool(down(0) != down(100000));
}
"""


def test_tail(tmp: str, lang: str) -> None:
    """A tail call that the language guarantees, clang's musttail or Zig's
    always_tail, needs nicebuild's tail-call option, and nicewasm turns
    it into a jump."""
    src = os.path.join(tmp, "tail")
    os.makedirs(src, exist_ok=True)
    source = os.path.join(src, "tail." + lang)
    with open(source, "w") as f:
        f.write(TAIL_C if lang == "c" else TAIL_ZIG)
    asm = os.path.join(src, "sp.nasm")
    with open(asm, "w") as f:
        f.write(SP_NASM)
    out = os.path.join(tmp, f"tail_{lang}.bin")
    what = f"{'C' if lang == 'c' else 'Zig'} tail calls"
    if check_build(what, ["--asm", asm, "-o", out, source], out):
        check_run(what, run(out), 0, [])


def after_standin(tmp: str, program: str) -> str:
    """The program of --monitor after the runtime's stand-in for a monitor,
    in one .bin file, as a monitor's image and a program's concatenate. The
    stand-in is assembled on its own, once."""
    monitor = os.path.join(tmp, "standin.bin")
    if not os.path.exists(monitor):
        subprocess.run([sys.executable, NICEASM, "-o", monitor, MONITOR], check=True)
    with open(program) as f:
        first = f.readline().split()[0]
    if first != "00040000":
        fail(os.path.basename(program), f"the program starts at {first}, not 00040000")
    full = program[:-4] + ".full.bin"
    with open(full, "w") as f, open(monitor) as m, open(program) as p:
        f.write(m.read() + p.read())
    return full


def test_c_monitor(tmp: str) -> None:
    """exit.c built with --monitor is a program for a monitor in ROM, at
    0x40000 (ABI.md, "Programs under a monitor"). It runs after the runtime's
    stand-in for a monitor. It prints through the stand-in's putc routine,
    and exit returns to the stand-in, which halts with the status in R1 and
    the 11 bytes written in R2. With --no-trap-report the other start-up
    file is used, and the program runs the same."""
    source = os.path.join(LIBC_TEST, "exit.c")
    for name, extra in (("under a monitor", []), ("under a monitor without the trap report", ["--no-trap-report"])):
        out = os.path.join(tmp, name.replace(" ", "_") + ".bin")
        if check_build("C " + name, ["--monitor", "-o", out] + extra + [source], out):
            check_run("C " + name, run(after_standin(tmp, out)), 0,
                      ["before", "0 1", "~R0  00000000 R1  00000003 R2  0000000b R3  [0-9a-f]{8}"])


# A Zig program that prints through nice.zig, so through nice_putc and the
# putc vector, for the build with --monitor.
HI_ZIG = """const nice = @import("nice");
export fn main() i32 {
    nice.write("Hi\\n");
    return 5;
}
"""


def test_zig_monitor(tmp: str) -> None:
    """A Zig program built with --monitor prints through the stand-in's putc
    routine, as nice.zig's output goes through nice_putc, and returns to the
    stand-in with main's result: R1 = 5, and the 3 bytes written in R2."""
    source = os.path.join(tmp, "hi.zig")
    with open(source, "w") as f:
        f.write(HI_ZIG)
    out = os.path.join(tmp, "hi_mon.bin")
    if check_build("Zig under a monitor", ["--monitor", "-o", out, source], out):
        check_run("Zig under a monitor", run(after_standin(tmp, out)), 0,
                  ["Hi", "~R0  00000000 R1  00000005 R2  00000003 R3  [0-9a-f]{8}"])


# Routines for a host (ABI.md), built with --entries. The address is not
# that of a program under a monitor.
ENTRIES = 0x9000
# Where the stand-in for a host keeps the results of its calls.
RESULTS = 0x1000
# What the stand-in leaves in R7 to R12, which the routines must keep.
KEPT = ["~R4  [0-9a-f]{8} R5  [0-9a-f]{8} R6  [0-9a-f]{8} R7  00000077",
        "R8  00000088 R9  00000099 R10 000000aa R11 000000bb",
        "~R12 000000cc R13 ffffff00 R14 [0-9a-f]{8} R15 [0-9a-f]{8}"]


def host_nasm(calls: List[Tuple[int, List[int]]], fpu: bool = False) -> str:
    """NICE assembly of a stand-in for a host, at 0: a program that calls
    routines at ENTRIES. It sets SP, gives R7 to R12 the values of KEPT,
    and for each (i, arguments) of calls puts the arguments in R1 to R4,
    calls entry i, and stores its result, R1, in the next word from
    RESULTS on. Then it halts. With fpu, it has one value on the FPU's
    stack (DEVICES.md §11) at each call, and stores the depth of that
    stack after the call in place of the result."""
    lines = ["                MOVE    R13, 0xFFFFFF00"]
    for r, mark in zip(range(7, 13), (0x77, 0x88, 0x99, 0xAA, 0xBB, 0xCC)):
        lines.append(f"                MOVE    R{r}, 0x{mark:02X}")
    for n, (entry, arguments) in enumerate(calls):
        if fpu:
            lines.append("                MOVE    @0xFFFFFF8C, 0x101      ; FPU_CMD: CLEAR 1")
            lines.append("                MOVE    @0xFFFFFF8B, 7          ; FPU_X_W: a write pushes")
        for k, value in enumerate(arguments):
            lines.append(f"                MOVE    R{k + 1}, 0x{value & 0xFFFFFFFF:08X}")
        lines.append(f"                CALL    0x{ENTRIES + entry:08X}")
        if fpu:
            lines.append("                AND     R1, @0xFFFFFF8D, 0x1F   ; FPU_STATUS: the depth")
        lines.append(f"                MOVE    @0x{RESULTS + n:08X}, R1")
    lines.append("                HALT")
    return "\n".join(lines) + "\n"


def after_host(program: str, name: str, calls: List[Tuple[int, List[int]]], fpu: bool = False) -> str:
    """The routines of --entries after the stand-in for a host that makes
    the calls, in one .bin file, as a host's image and its routines' are
    in one memory. The words that the routines reserve and their image
    leaves out hold 0xDEADBEEF, as a host's memory holds what was there
    before: a module that is not started then finds no 0 in its static
    data that starts as 0."""
    base = f"{program[:-4]}.{name}"
    with open(base + ".nasm", "w") as f:
        f.write(host_nasm(calls, fpu))
    subprocess.run([sys.executable, NICEASM, "-o", base + ".host.bin", base + ".nasm"], check=True)
    with open(program) as f:
        image = f.read()
    listed = [int(line.split()[0], 16) for line in image.splitlines()]
    if listed[0] != ENTRIES:
        fail(os.path.basename(program), f"the routines start at {listed[0]:08x}, not {ENTRIES:08x}")
    left_out = sorted(set(range(listed[0], listed[-1])) - set(listed))
    if not left_out:
        fail(os.path.basename(program), "the image reserves no word")
    with open(base + ".bin", "w") as f, open(base + ".host.bin") as h:
        f.write(h.read() + image + "".join(f"{a:08x} deadbeef\n" for a in left_out))
    return base + ".bin"


def results(words: List[int]) -> str:
    """The line of the emulator's dump of the stand-in's results."""
    return f"{RESULTS:08x}: " + " ".join(f"{w & 0xFFFFFFFF:08x}" for w in words)


def run_host(program: str, name: str, calls: List[Tuple[int, List[int]]],
             fpu: bool = False) -> subprocess.CompletedProcess[str]:
    """Runs the routines after the stand-in for a host, and dumps the
    results of the calls, or with fpu the depth of the FPU's stack after
    each."""
    return run(after_host(program, name, calls, fpu), options=["-d", f"0x{RESULTS:x}:{len(calls)}"])


# Routines in C. tally keeps a table that starts as 0, in no data segment,
# a count that starts as 100, in one, and the number of times the
# constructor ran: so its result shows whether ___wasm_start ran, once.
# The constructor also calls spoil, in assembly, which changes R1 to R6 as
# a function may: so ___wasm_start returns with the arguments of the
# first call lost, unless the start-up code keeps them. scale is a float
# operation, greet prints with the C library and calls a function in
# assembly, leave calls exit, and stop traps.
ENTRIES_C = """#include <stdio.h>
#include <stdlib.h>
extern int twice(int);
extern void spoil(void);

static int table[8];
static int calls = 100;
static int ctors;

__attribute__((constructor)) static void init(void) {
    volatile int *p = &ctors;
    *p = *p + 1;
    spoil();
}

int tally(int i, int a, int b, int c) {
    volatile int *t = table;
    t[i] += a + b + c;
    calls++;
    return t[i] + 1000 * calls + 1000000 * ctors;
}

int scale(int x) {
    volatile float f = x;
    return (int)(f * 1.5f);
}

int greet(int n) {
    printf("entry %d\\n", twice(n));
    return twice(n) + 1;
}

int leave(int status) { exit(status); }

int stop(void) { __builtin_trap(); }
"""
SPOIL_NASM = """_spoil          MOVE    R1, 0x5151
                MOVE    R2, 0x5252
                MOVE    R3, 0x5353
                MOVE    R4, 0x5454
                MOVE    R5, 0x5555
                MOVE    R6, 0x5656
                MOVE    R15, @R13++
"""
# The table of entries, in another order than the source's.
ENTRIES_C_NAMES = ["scale", "tally", "greet", "leave", "stop"]
# The calls: the first has four arguments, which the start of the module
# must keep. tally(1, 2, 3, 4) adds 9 to table[1], and is the call 101:
# 9 + 101000 + 1000000 for the one constructor. scale(5) is 7.5 toward
# zero. The second tally(1, 2, 3, 4) finds the 9: 18 + 102000 + 1000000.
# scale(-3) is -4.5 toward zero. tally(2, 1, 1, 1) is 3 + 103000 + 1000000.
# greet(21) prints 42 and returns 43.
ENTRIES_C_CALLS = [(1, [1, 2, 3, 4]), (0, [5]), (1, [1, 2, 3, 4]), (0, [-3]), (1, [2, 1, 1, 1]), (2, [21])]
ENTRIES_C_RESULTS = [1101009, 7, 1102018, -4, 1103003, 43]


def start_code(full: str) -> str:
    """The start-up code of a joined program: the lines before the module."""
    with open(full) as f:
        text = f.read()
    return text[:text.index("; Translated from ")]


def test_c_entries(tmp: str) -> None:
    """Routines in C built with --entries (ABI.md, "Routines for a host").
    The stand-in for a host calls them in turn at the words of the table,
    in the order of --export: the results are right only if the module
    started once, at the first call, with that call's four arguments
    kept, which the constructor changes; R7 to R13 come back; exit halts
    with its status; and a trap prints the report, or with
    --no-trap-report halts without it. The same holds with --inline-fpu.
    A value that the host has on the FPU's stack is gone after the first
    call, as the start of a module with floats empties that stack, and is
    there after the second (ABI.md). The generated start-up code is laid
    out as nicefmt lays it out, and the .sym file has the entries at
    their addresses. Only the start of the memory is reserved, and the
    code of each entry is at an even address. --limit at the word after
    the program changes nothing, and one word lower it fails and leaves
    no file, also for a program at 0. A name that no file defines is the
    linker's to report, or nicebuild's where --asm lets the link leave it
    undefined."""
    src = os.path.join(tmp, "entries")
    os.makedirs(src)
    source = os.path.join(src, "entries.c")
    asm = os.path.join(src, "host.nasm")
    lone = os.path.join(src, "lone.c")
    for path, text in ((source, ENTRIES_C), (asm, TWICE_NASM + SPOIL_NASM),
                       (lone, "int lone(void) { return 1; }\n")):
        with open(path, "w") as f:
            f.write(text)
    base = (["--entries", f"0x{ENTRIES:X}"] + [a for name in ENTRIES_C_NAMES for a in ("--export", name)]
            + ["--asm", asm, source])
    first = os.path.join(tmp, "entries_c_0.bin")
    for i, (name, extra) in enumerate((("", ["--symbols", "--keep"]), (", --inline-fpu", ["--inline-fpu"]),
                                       (", without the trap report", ["--no-trap-report"]))):
        what = "C routines for a host" + name
        out = os.path.join(tmp, f"entries_c_{i}.bin")
        if not check_build(what, ["-o", out] + extra + base, out):
            continue
        check_run(what, run_host(out, "calls", ENTRIES_C_CALLS), 0,
                  ["entry 42", "~Halted \\(HALT\\) after .*", results(ENTRIES_C_RESULTS)] + KEPT)
        check_run(what + ", the FPU's stack", run_host(out, "fpu", [(0, [5]), (0, [5])], fpu=True), 0,
                  ["~Halted \\(HALT\\) after .*", results([0, 1])])
        check_run(what + ", exit", run_host(out, "exit", [(3, [3])]), 0,
                  ["~Halted \\(HALT\\) after .*", "~R0  00000000 R1  00000003 .*", results([0])])
        check_run(what + ", a trap", run_host(out, "trap", [(4, [])]), 2,
                  ["!trap 1:" if "--no-trap-report" in extra else "~trap 1: unreachable at [0-9a-f]{8}",
                   results([0])])
    if not os.path.exists(first):
        return
    what = "C routines for a host"
    with open(os.path.join(src, "start.nasm"), "w") as f:
        f.write(start_code(first[:-4] + ".full.nasm"))
    p = subprocess.run([sys.executable, NICEFMT, os.path.join(src, "start.nasm")], capture_output=True, text=True)
    if p.returncode != 0:
        fail(what + ": the layout of the start-up code", p.stdout + p.stderr)
    check_symbols(what + " --symbols", first[:-4] + ".sym")
    with open(first[:-4] + ".sym") as f:
        sym = f.read().splitlines()
    for i, name in enumerate(ENTRIES_C_NAMES):
        if f"{ENTRIES + i:08x} ___entry.{name}" not in sym:
            fail(what + " --symbols", f"no ___entry.{name} at {ENTRIES + i:08x}")
        code = [line.split()[0] for line in sym if line.endswith(f" ___entries.{i}")]
        if len(code) != 1 or int(code[0], 16) % 2:
            fail(what + " --symbols", f"the code of entry {i} is at {' '.join(code) or 'no address'}")
    # The word after the program: the runtime is joined last, so the last
    # word of the image is the program's last.
    with open(first) as f:
        image = f.read()
    end = int(image.splitlines()[-1].split()[0], 16) + 1
    if end - ENTRIES >= 16384:
        fail(what, f"the routines take {end - ENTRIES} words, with the whole page of their memory")
    limited = os.path.join(tmp, "entries_limit.bin")
    if check_build(what + ", --limit at the end", ["--limit", f"0x{end:X}", "-o", limited] + base, limited):
        with open(limited) as f:
            if f.read() != image:
                fail(what + ", --limit at the end", "--limit changed the program")
    over = os.path.join(tmp, "entries_over.bin")
    for name, args, message in (
            ("--limit at the last word", ["--limit", str(end - 1), "-o", over] + base,
             rf"nicebuild: the program ends at 0x{end - 1:08X}, not below --limit 0x{end - 1:08X}"),
            ("--limit of a program at 0", ["--limit", "16", "-o", over, os.path.join(LIBC_TEST, "abort.c")],
             r"nicebuild: the program ends at 0x0000[0-9A-F]{4}, not below --limit 0x00000010"),
            ("an --export that the C lacks, with --asm", ["-o", over] + base + ["--export", "nosuch"],
             r"nicebuild: --export nosuch: the module exports no function of that name"),
            ("an --export that the C lacks", ["--entries", "0x9000", "--export", "nosuch", "-o", over, lone],
             r"nicebuild: clang failed with status 1")):
        p = build(args)
        if p.returncode != 1 or not any(re.fullmatch(message, line) for line in p.stderr.splitlines()) or p.stdout:
            fail(what + ", " + name, f"exit status {p.returncode}\n{p.stdout}{p.stderr}")
        if os.path.exists(over):
            fail(what + ", " + name, "a .bin file of a build that failed")
            os.remove(over)


# Routines in Zig and in Rust, as tally of ENTRIES_C without a constructor:
# tally(i, a) adds a to table[i], which starts as 0, counts the call from
# 100, and returns table[i] + 1000 times the count. twice doubles. Zig also
# exports a global, which is no function.
ENTRIES_OTHER = {
    "zig": """var table: [8]u32 = @splat(0);
var calls: u32 = 100;
export var level: u32 = 5;

export fn tally(i: u32, a: u32) u32 {
    table[i & 7] +%= a;
    calls += 1;
    return table[i & 7] + 1000 * calls;
}

export fn twice(a: u32) u32 {
    return a * 2;
}
""",
    "rs": """#![no_std]

use core::sync::atomic::{AtomicU32, Ordering::Relaxed};

static TABLE: [AtomicU32; 8] = [const { AtomicU32::new(0) }; 8];
static CALLS: AtomicU32 = AtomicU32::new(100);

#[no_mangle]
pub extern "C" fn tally(i: u32, a: u32) -> u32 {
    let sum = TABLE[i as usize & 7].fetch_add(a, Relaxed) + a;
    sum + 1000 * (CALLS.fetch_add(1, Relaxed) + 1)
}

#[no_mangle]
pub extern "C" fn twice(a: u32) -> u32 {
    a * 2
}

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    core::arch::wasm32::unreachable()
}
""",
}


def test_entries(tmp: str, lang: str) -> None:
    """Routines in Zig and in Rust built with --entries: the compiler
    exports the functions, and --export orders the table, here not as the
    source has them. tally(1, 7) is 7 + 101000, twice(21) is 42, and the
    second tally(1, 7) is 14 + 102000. A name that the module does not
    export, or exports as a global, is an error."""
    what = {"zig": "Zig", "rs": "Rust"}[lang] + " routines for a host"
    source = os.path.join(tmp, f"entries.{lang}")
    with open(source, "w") as f:
        f.write(ENTRIES_OTHER[lang])
    out = os.path.join(tmp, f"entries_{lang}.bin")
    base = ["--entries", f"0x{ENTRIES:X}", "--export", "twice", "--export", "tally"]
    if check_build(what, base + ["-o", out, source], out):
        check_run(what, run_host(out, "calls", [(1, [1, 7]), (0, [21]), (1, [1, 7])]), 0,
                  ["~Halted \\(HALT\\) after .*", results([101007, 42, 102014])] + KEPT)
    over = os.path.join(tmp, f"entries_{lang}_over.bin")
    for name in ["nosuch"] + (["level"] if lang == "zig" else []):
        p = build(base + ["--export", name, "-o", over, source])
        message = f"nicebuild: --export {name}: the module exports no function of that name"
        if p.returncode != 1 or message not in p.stderr.splitlines() or p.stdout or os.path.exists(over):
            fail(f"{what}, --export {name}", f"exit status {p.returncode}\n{p.stdout}{p.stderr}")


def image_changes(program: str) -> List[int]:
    """Runs a .bin file and dumps its image after the halt. Returns the
    addresses of the words of the image that the run changed."""
    image = {}
    with open(program) as f:
        for line in f:
            addr, word = line.split()
            image[int(addr, 16)] = int(word, 16)
    p = subprocess.run([NICEEMU, "-d", f"0:{max(image) + 1}", program], stdin=subprocess.DEVNULL,
                       capture_output=True, text=True)
    after = {}
    for line in p.stdout.splitlines():
        m = re.fullmatch(r"([0-9a-f]{8}):((?: [0-9a-f]{8})+)", line)
        if m:
            for i, w in enumerate(m.group(2).split()):
                after[int(m.group(1), 16) + i] = int(w, 16)
    return [a for a in sorted(image) if after.get(a) != image[a]]


# A C program for code in a ROM, with a data segment, static data that is
# 0 at the start, the C library's printf, and a stack, which printf's
# buffer is on. counter is 0 plus table[2] = 3.
ROM_C = """#include <stdio.h>
static int counter;
static int table[3] = {1, 2, 3};
int main(void) {
    counter += table[2];
    printf("rom %d\\n", counter);
    return counter;
}
"""
FLOAT_C = "int main(void) { volatile float f = 3; return (int)(f * 1.5f); }\n"


def test_rom(tmp: str, lang: str) -> None:
    """A program built with --ram, for code that runs from a ROM, runs
    from the image at 0 with its words in RAM at 0xFFFFF000, below the
    stack, and leaves every word of the image as it was. In C, so does a
    program that uses floats, whose library uses the FPU."""
    what = {"c": "C", "zig": "Zig", "rs": "Rust"}[lang] + " for a ROM"
    if lang == "c":
        source = os.path.join(tmp, "rom.c")
        with open(source, "w") as f:
            f.write(ROM_C)
        lines = ["rom 3", "~R0  00000000 R1  00000003 .*"]
    else:
        source = os.path.join(HERE, "hello.zig" if lang == "zig" else "hellors.rs")
        lines = ["Hello, " + ("NICE!" if lang == "zig" else "Rust!")]
    out = os.path.join(tmp, f"rom_{lang}.bin")
    if check_build(what, ["--ram", "0xFFFFF000", "-o", out, source], out):
        check_run(what, run(out), 0, lines)
        changed = image_changes(out)
        if changed:
            fail(what, f"{len(changed)} words of the image changed, the first at {changed[0]:08x}")
    if lang == "c":
        source = os.path.join(tmp, "float.c")
        with open(source, "w") as f:
            f.write(FLOAT_C)
        out = os.path.join(tmp, "float_rom.bin")
        if check_build("C with floats for a ROM", ["--ram", "0xFFFFF000", "-o", out, source], out):
            check_run("C with floats for a ROM", run(out), 0, ["~R0  00000000 R1  00000004 .*"])
            changed = image_changes(out)
            if changed:
                fail("C with floats for a ROM", f"{len(changed)} words of the image changed")


# A program with floats in each language: 3 * 3 * 1.5, through memory
# that the compiler must read, so that the arithmetic is the program's,
# rounded toward zero, 13.
FLOATS = {
    "c": "int main(void) { volatile float f = 3; return (int)(f * f * 1.5f); }\n",
    "zig": """export fn main() i32 {
    var f: f32 = 3;
    const p: *volatile f32 = &f;
    return @intFromFloat(p.* * p.* * 1.5);
}
""",
    "rs": """#![no_std]

#[no_mangle]
pub extern "C" fn main() -> i32 {
    let f = 3.0f32;
    let v = unsafe { core::ptr::read_volatile(&f) };
    (v * v * 1.5) as i32
}

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    core::arch::wasm32::unreachable()
}
""",
}
FLOATS_RESULT = "~R0  00000000 R1  0000000d .*"


def reserved_words(nasm: str) -> Optional[int]:
    """The words that the translated module reserves for its linear memory."""
    with open(nasm) as f:
        m = re.search(r"^___wasm_memory\n +\.RES +(\d+)$", f.read(), re.M)
    return int(m.group(1)) if m else None


def test_floats(tmp: str, lang: str) -> None:
    """A program with floats gives its result when built by default, which
    joins the float library of the FPU, and with --inline-fpu, whose module
    writes the FPU's CMD itself. The module of --memory-bytes reserves the
    bytes given, rounded up to a word."""
    what = {"c": "C", "zig": "Zig", "rs": "Rust"}[lang] + " with floats"
    source = os.path.join(tmp, f"floats.{lang}")
    with open(source, "w") as f:
        f.write(FLOATS[lang])
    for i, (name, extra) in enumerate((("", []), (", --inline-fpu", ["--inline-fpu"]),
                                       (", --memory-bytes 8190", ["--memory-bytes", "8190"]))):
        out = os.path.join(tmp, f"floats_{lang}_{i}.bin")
        if not check_build(what + name, ["--keep", "-o", out] + extra + [source], out):
            continue
        check_run(what + name, run(out), 0, [FLOATS_RESULT])
        with open(out[:-4] + ".nasm") as f:
            inline = "@__fpu.cmd," in f.read()
        if inline != (extra == ["--inline-fpu"]):
            fail(what + name, f"the module {'writes' if inline else 'does not write'} the FPU's CMD")
        words = reserved_words(out[:-4] + ".nasm")
        if "--memory-bytes" in extra and words != 2048:
            fail(what + name, f"the module reserves {words} words for its memory, not 2048")


# Programs without floats that export a function with the name of a routine
# of the float library, log in Zig and round in C, whose labels, _log and
# _round, the library defines too. Each returns 3 * 5.
OWN_NAMES = {
    "zig": """var a: i32 = 5;
export fn log(x: i32) i32 {
    return x * 3;
}
export fn main() i32 {
    const p: *volatile i32 = &a;
    return log(p.*);
}
""",
    "c": """volatile int a = 5;
__attribute__((export_name("round"))) int round_(int x) { return x * 3; }
int main(void) { return round_(a); }
""",
}
# The same C program with a float operation, which needs the library.
OWN_NAME_FLOAT_C = """volatile int a = 5;
volatile float f = 1.5f;
__attribute__((export_name("round"))) int round_(int x) { return x * 3; }
int main(void) { return round_(a) + (int)(f * f); }
"""


def test_own_names(tmp: str, lang: str) -> None:
    """A program that defines a label of the float library and uses none of
    them is built without the library, and runs: the label is the
    program's own. With a float operation, the library is joined, and the
    label is then defined twice, which the assembler reports (runtime
    README, Float library)."""
    what = {"c": "C", "zig": "Zig"}[lang] + " with a function named as one of the float library's"
    source = os.path.join(tmp, f"own.{lang}")
    with open(source, "w") as f:
        f.write(OWN_NAMES[lang])
    out = os.path.join(tmp, f"own_{lang}.bin")
    if check_build(what, ["-o", out, source], out):
        check_run(what, run(out), 0, ["~R0  00000000 R1  0000000f .*"])
    if lang != "c":
        return
    source = os.path.join(tmp, "own_float.c")
    with open(source, "w") as f:
        f.write(OWN_NAME_FLOAT_C)
    out = os.path.join(tmp, "own_float.bin")
    p = build(["-o", out, source])
    lines = p.stderr.splitlines()
    if (p.returncode != 1 or "nicebuild: niceasm.py failed with status 1" not in lines
            or not any(re.fullmatch(r".*: error: symbol '_round' is already defined on line \d+", line)
                       for line in lines)):
        fail(what + ", and a float", f"exit status {p.returncode}\n{p.stdout}{p.stderr}")
    if os.path.exists(out):
        fail(what + ", and a float", "a .bin file of a program that does not assemble")


# A C program whose only use of the float library is pow, a function of
# math.h, with no float operation of its own. 2^10 is 1024, whose bits are
# 0x4090000000000000, and main returns the high 12, 0x409.
POW_C = """#include <math.h>
#include <string.h>
volatile double base = 2, exponent = 10;
int main(void) {
    double r = pow(base, exponent);
    unsigned long long bits;
    memcpy(&bits, &r, sizeof bits);
    return (int)(bits >> 52);
}
"""


def test_pow(tmp: str) -> None:
    """A program that names only a function of math.h, _pow, and no
    routine of a float operation, is joined with the float library, and
    runs. Without the FPU it traps with code 9 at its start, and the
    trap report names the code."""
    what = "C with pow as its only float"
    source = os.path.join(tmp, "pow.c")
    with open(source, "w") as f:
        f.write(POW_C)
    out = os.path.join(tmp, "pow.bin")
    if not check_build(what, ["--keep", "-o", out, source], out):
        return
    with open(os.path.join(ROOT, "runtime", "float_fpu.nasm")) as f:
        operations = set(re.findall(r"^(__[A-Za-z0-9_.]+)", f.read(), re.M))
    with open(out[:-4] + ".nasm") as f:
        named = operations & set(re.findall(r"[A-Za-z0-9_.]+", f.read()))
    if named:
        fail(what, f"the program also names {' '.join(sorted(named))}")
    check_run(what, run(out), 0, ["~R0  00000000 R1  00000409 .*"])
    check_run(what + ", without the FPU", run(out, options=["--no-fpu"]), 2,
              ["~trap 9: no FPU at [0-9a-f]{8}", "~R0  00000000 R1  00000009 .*"])


def test_unwritable(tmp: str) -> None:
    """An output directory without write permission is found before the build.
    Root writes anywhere, so the test is skipped for root."""
    if os.geteuid() == 0:
        return
    locked = os.path.join(tmp, "locked")
    os.makedirs(locked)
    os.chmod(locked, 0o500)
    out = os.path.join(locked, "x.bin")
    p = build(["-o", out, "a.c"])
    if p.returncode != 1 or f"nicebuild: {out}: Permission denied" not in p.stderr.splitlines():
        fail("an output directory without write permission", f"exit status {p.returncode}\n{p.stderr}")
    os.chmod(locked, 0o700)


def test_zig(tmp: str) -> None:
    """hello.zig greets and returns 0. --symbols names every function, so it
    keeps the wasm's names, and the .bin is the same with and without it."""
    source = os.path.join(HERE, "hello.zig")
    out = os.path.join(tmp, "hello.bin")
    plain = os.path.join(tmp, "plain.bin")
    if check_build("Zig build", ["--symbols", "-o", out, source], out):
        check_symbols("Zig --symbols", out[:-4] + ".sym")
        check_run("Zig", run(out, out[:-4] + ".sym"), 0, ["Hello, NICE!"])
    if check_build("Zig build without --symbols", ["-o", plain, source], plain):
        with open(out, "rb") as f, open(plain, "rb") as g:
            if f.read() != g.read():
                fail("--symbols changed the Zig program")


def test_rust(tmp: str) -> None:
    """hellors.rs greets and returns 0, and --symbols names every function."""
    source = os.path.join(HERE, "hellors.rs")
    out = os.path.join(tmp, "hellors.bin")
    if check_build("Rust build", ["--symbols", "-o", out, source], out):
        check_symbols("Rust --symbols", out[:-4] + ".sym")
        check_run("Rust", run(out, out[:-4] + ".sym"), 0, ["Hello, Rust!"])


def compiler(variable: str, default: str) -> Optional[str]:
    """The compiler that nicebuild.py would run, if it is installed."""
    return shutil.which(os.environ.get(variable, default))


def clang_for_wasm32(clang: str) -> bool:
    """Whether clang has the wasm32 target and finds wasm-ld and llvm-ar."""
    p = subprocess.run([clang, "--target=wasm32", "-x", "c", "-c", "-o", os.devnull, "-"],
                       input="int x;\n", capture_output=True, text=True)
    ld = subprocess.run([clang, "--target=wasm32", "-print-prog-name=wasm-ld"], capture_output=True, text=True)
    return p.returncode == 0 and os.path.isabs(ld.stdout.strip()) and compiler("AR", "llvm-ar") is not None


def rustc_for_wasm32(rustc: str) -> bool:
    """Whether rustc has the wasm32-unknown-unknown target installed."""
    p = subprocess.run([rustc, "--print", "sysroot"], capture_output=True, text=True)
    return p.returncode == 0 and os.path.isdir(
        os.path.join(p.stdout.strip(), "lib", "rustlib", "wasm32-unknown-unknown"))


def main() -> None:
    for args, message in ERRORS:
        p = build(args)
        if p.returncode != 1 or message not in p.stderr.splitlines() or p.stdout:
            fail(" ".join(args), f"exit status {p.returncode}\n{p.stdout}{p.stderr}")
    for var, name, ext in [("CLANG", "clang", "c"), ("ZIG", "zig", "zig"), ("RUSTC", "rustc", "rs")]:
        env = dict(os.environ, **{var: "no-such-compiler"})
        p = subprocess.run([sys.executable, NICEBUILD, f"a.{ext}"], env=env, capture_output=True, text=True)
        message = f"nicebuild: no-such-compiler: not found; install it or set {var}"
        if p.returncode != 1 or message not in p.stderr.splitlines() or p.stdout:
            fail(f"missing {name}", f"exit status {p.returncode}\n{p.stdout}{p.stderr}")
    with tempfile.TemporaryDirectory() as tmp:
        test_unwritable(tmp)
    ran = ["errors"]
    skipped = []
    with tempfile.TemporaryDirectory() as tmp:
        clang = compiler("CLANG", "clang")
        if clang and clang_for_wasm32(clang):
            test_c(tmp)
            test_c_options(tmp)
            test_c_monitor(tmp)
            test_c_entries(tmp)
            test_rom(tmp, "c")
            test_tail(tmp, "c")
            test_floats(tmp, "c")
            test_own_names(tmp, "c")
            test_pow(tmp)
            ran.append("C")
        else:
            skipped.append("C (no clang, wasm-ld, or llvm-ar for wasm32)")
        if compiler("ZIG", "zig"):
            test_zig(tmp)
            test_zig_monitor(tmp)
            test_entries(tmp, "zig")
            test_rom(tmp, "zig")
            test_tail(tmp, "zig")
            test_floats(tmp, "zig")
            test_own_names(tmp, "zig")
            ran.append("Zig")
        else:
            skipped.append("Zig (no zig)")
        rustc = compiler("RUSTC", "rustc")
        if rustc and rustc_for_wasm32(rustc):
            test_rust(tmp)
            test_entries(tmp, "rs")
            test_rom(tmp, "rs")
            test_floats(tmp, "rs")
            ran.append("Rust")
        else:
            skipped.append("Rust (no rustc for wasm32)")
    note = f"; skipped {', '.join(skipped)}" if skipped else ""
    if failed:
        sys.exit(f"FAIL build.py ({failed} failures{note})")
    print(f"PASS build.py ({', '.join(ran)}{note})")


if __name__ == "__main__":
    main()
