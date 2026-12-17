#!/usr/bin/env python3
"""nicebuild - builds C, Zig, or Rust sources into a NICE .bin file.

Runs the steps of README.md: clang, zig, or rustc to wasm, nicewasm.py,
joining with the runtime, and niceasm.py. The language comes from the
extension of the inputs: .c, .zig, or .rs. C is linked with the C library of
runtime/libc, and Zig gets runtime/nice.zig as the module nice. Zig and Rust
take one source file, the root of the program.

Usage: nicebuild.py [-o output.bin] [-O LEVEL] [-I DIR] [-D MACRO[=VALUE]]
                    [--stack BYTES] [--memory BYTES] [--no-mpu] [--inline-fpu]
                    [--no-bounds-checks] [--trust-alignment] [--byte-windows] [--memory-pages N] [--asm FILE]...
                    [--memory-bytes BYTES] [--no-trap-report] [--monitor] [--ram ADDR]
                    [--entries ADDR --export NAME...] [--limit ADDR]
                    [--long] [--symbols] [--keep]
                    input.c... | input.zig | input.rs
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from typing import Callable, List, Optional, Set

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RUNTIME = os.path.join(ROOT, "runtime")
LIBC = os.path.join(RUNTIME, "libc")


def run(cmd: List[str]) -> None:
    """Runs a command, and exits with its status if it fails. The command
    gets no MAKEFLAGS: when this script runs from a parallel make, the flags
    name a jobserver whose file descriptors a Python child does not have,
    and make and rustc, which both use it, would warn about that."""
    env = os.environ.copy()
    env.pop("MAKEFLAGS", None)
    env.pop("MFLAGS", None)
    try:
        status = subprocess.run(cmd, env=env).returncode
    except OSError as e:
        sys.exit(f"nicebuild: {cmd[0]}: {e.strerror}")
    if status != 0:
        # A Python script is named, not the interpreter.
        name = cmd[1] if os.path.basename(cmd[0]).startswith("python") else cmd[0]
        sys.exit(f"nicebuild: {os.path.basename(name)} failed with status {status}")


def need_compiler(lang: str) -> None:
    """Exits with a clear message if the compiler of lang is not installed."""
    var, default = {"c": ("CLANG", "clang"), "zig": ("ZIG", "zig"), "rust": ("RUSTC", "rustc")}[lang]
    tool = os.environ.get(var, default)
    if shutil.which(tool) is None:
        sys.exit(f"nicebuild: {tool}: not found; install it or set {var}")


def read(path: str) -> str:
    with open(path, encoding="latin-1") as f:
        return f.read()


LANGUAGES = {".c": "c", ".zig": "zig", ".rs": "rust"}


def language(inputs: List[str]) -> str:
    """The language of the inputs, from their extensions."""
    found = set()
    for path in inputs:
        ext = os.path.splitext(path)[1].lower()
        if ext not in LANGUAGES:
            sys.exit(f"nicebuild: {path}: unknown extension; expected .c, .zig, or .rs")
        found.add(LANGUAGES[ext])
    if len(found) > 1:
        sys.exit("nicebuild: the inputs are in more than one language")
    lang = found.pop()
    if lang != "c" and len(inputs) > 1:
        sys.exit(f"nicebuild: {lang} takes one source file, the root of the program")
    return lang


def float_labels(float_nasm: str) -> Set[str]:
    """The labels that the float library defines for a program to use: its
    routines, ___name for the float operations and _name for the functions
    of math.h, and the names of the FPU's words, __fpu.*, for --inline-fpu."""
    return set(re.findall(r"^(_[A-Za-z0-9_.]+)", float_nasm, re.M))


def uses_float_library(float_nasm: str, program: str) -> bool:
    """Whether the translated program uses a label of the float library. A
    label that the program defines itself is no use of the library: a
    program without floats may export a function log or round of its own,
    whose label is _log or _round, as the library's is."""
    defined = set(re.findall(r"^([A-Za-z0-9_.]+)", program, re.M))
    used = set(re.findall(r"[A-Za-z0-9_.]+", program)) - defined
    return bool(float_labels(float_nasm) & used)


def address(option: str, text: Optional[str]) -> Optional[int]:
    """The address that an option was given, decimal or hex with 0x, or None
    without the option."""
    if text is None:
        return None
    hexadecimal = re.fullmatch(r"0[xX]([0-9A-Fa-f]+)", text)
    value = int(hexadecimal.group(1), 16) if hexadecimal else int(text) if re.fullmatch(r"[0-9]+", text) else -1
    if not 0 <= value < 1 << 32:
        sys.exit(f"nicebuild: {option} must be an address, decimal or hex with 0x, up to 0xFFFFFFFF,"
                 f" not {text}")
    return value


def exported_functions(program: str) -> Set[str]:
    """The names of the functions that the translated program exports. An
    exported function or global has the label _name on a line of its own
    (WASM.md), and a function's own label, W.fN, follows it, after the
    function's other names, where a global's is W.gN."""
    names: Set[str] = set()
    group: List[str] = []
    for line in program.splitlines() + [""]:
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_.]*", line):
            group.append(line)
            continue
        if any(re.fullmatch(r"W\.f\d+", label) for label in group):
            names.update(label[1:] for label in group if label.startswith("_"))
        group = []
    return names


def asm(label: str = "", cond: str = "", op: str = "", args: str = "", comment: str = "") -> str:
    """A line of NICE assembly in the columns of CONTRIBUTING.md: the label
    in 0, the condition in 8, the mnemonic in 16, the operands in 24, and
    the comment in 40, or after one space where the code reaches it."""
    code = f"{label:<8}{cond:<8}{op:<8}{args}".rstrip()
    if comment:
        code = (code.ljust(40) if len(code) < 40 else code + " ") + "; " + comment
    return code + "\n"


def entries_start(addr: int, names: List[str], report: bool) -> str:
    """The start-up code of --entries, for routines that a host calls
    (ABI.md, "Routines for a host"): the table of entries at addr, one
    jump for each of the names, the code of each entry, which starts the
    module at the first call after a load, and what every start-up file
    defines, _exit and the two vectors, whose trap vector holds the trap
    report if report."""
    out = [f"; Start-up code for routines that a host calls (ABI.md, \"Routines for a\n"
           f"; host\"), as nicebuild.py --entries 0x{addr:08X} makes it.\n\n"
           f"; The table of entries, one word for each function: the host calls the\n"
           f"; entry at 0x{addr:08X} + i as a function of ABI.md.\n",
           asm(op=".ORG", args=f"0x{addr:08X}")]
    for i, name in enumerate(names):
        out += [f"___entry.{name}\n", asm(op="JMP", args=f"___entries.{i}", comment=f"0x{addr + i:08X}")]
    out.append("\n; The code of an entry: it starts the module at the first call after a\n"
               "; load, and then jumps to its function, a tail call, so the function\n"
               "; returns to the host. An entry takes 4 steps once the module has started.\n")
    for i, name in enumerate(names):
        out += [asm(op=".ALIGN", args="2"), f"___entries.{i}\n",
                asm(op="TST", args="@___entries.ready"),
                asm(cond="?Z", op="CALL", args="___entries.start"),
                asm(op="JMP", args=f"_{name}")]
    out.append("\n; ___entries.start: calls ___wasm_start, which may change R1-R6, with the\n"
               "; arguments of the entry's call, R1-R4, kept. Then it sets\n"
               "; ___entries.ready, so a trap in ___wasm_start leaves the module to start\n"
               "; again. The word is 0 in the image, so a load starts the module again.\n"
               "___entries.start\n")
    out += [asm(op="PUSH", args=f"R{r}") for r in (1, 2, 3, 4)]
    out += [asm(op="CALL", args="___wasm_start"), asm(op="MOVE", args="@___entries.ready, 1")]
    out += [asm(op="POP", args=f"R{r}") for r in (4, 3, 2, 1)]
    out += [asm(op="RET"), "___entries.ready\n", asm(op=".DAT", args="0")]
    out.append("\n; exit: halts with the status in R1. A routine returns to its host by\n"
               "; returning (ABI.md).\n" + asm(label="_exit", op="HALT"))
    out.append("\n; The vectors that lib.nasm jumps through (ABI.md), as the other start-up\n"
               "; files have them: the trap vector holds "
               + ("the trap report of trapmsg.nasm,\n" if report else "the default handler of lib.nasm,\n")
               + "; and the putc vector ___console_putc of lib.nasm, which writes the console.\n"
               "___wasm_trap_vector\n" + asm(op=".DAT", args="___trap_report" if report else "___wasm_trap")
               + "___putc_vector\n" + asm(op=".DAT", args="___console_putc"))
    return "".join(out)


def program_end(sym: str) -> int:
    """The address of ___program_end in the assembler's file sym: the word
    after the program, which --limit joins as its last line."""
    for line in read(sym).splitlines():
        addr, label = line.split(" ", 1)
        if label == "___program_end":
            return int(addr, 16)
    sys.exit("nicebuild: the assembler's symbols lack ___program_end")


def write_symbols(sym: str, program: str, output: str) -> None:
    """Writes the labels of the assembler's file sym to output, but with the
    name of each wasm function, from the comment before it in program, in
    place of its label W.fN, and without the labels inside the functions."""
    names = {f"W.f{n}": name for n, name in re.findall(r"^; Function (\d+): (\S+)$", program, re.M)}
    lines = []
    for line in read(sym).splitlines():
        addr, label = line.split(" ", 1)
        if re.match(r"W\.f\d+\.", label):
            continue
        lines.append(f"{addr} {names.get(label, label)}")
    with open(output, "w", encoding="latin-1", newline="") as f:
        f.write("\n".join(lines) + "\n")


def write_output(path: str, write: Callable[[], object]) -> None:
    """Writes the output file path with write, and exits with the file's
    name and the reason if it cannot be written."""
    try:
        write()
    except OSError as e:
        sys.exit(f"nicebuild: {path}: {e.strerror}")


def compile_wasm(lang: str, args: argparse.Namespace, wasm: str) -> None:
    """Compiles the inputs to the wasm module in the file wasm. With --ram
    or --memory-bytes, the module exports __heap_base, the end of its
    static data, so that nicewasm can reserve the memory up to there
    (README.md)."""
    heap = ["--export=__heap_base"] if args.ram is not None or args.memory_bytes is not None else []
    # A program exports main. Routines for a host export their entries, and
    # __wasm_call_ctors, so that ___wasm_start calls the constructors once:
    # without that export, wasm-ld wraps each exported function in one that
    # calls them first, at every call (WASM.md, Start-up).
    exports = args.exports + ["__wasm_call_ctors"] if args.entries is not None else ["main"]
    if lang == "c":
        run([os.environ.get("CLANG", "clang"), "--target=wasm32", "-mbulk-memory", "-mtail-call",
             f"-O{args.opt or '2'}", "-ffreestanding",
             "-nostdlibinc", "-isystem", os.path.join(LIBC, "include"),
             *[f"-I{d}" for d in args.includes], *[f"-D{d}" for d in args.defines],
             *(["-Wl,--allow-undefined"] if args.asm else []),
             "-nostdlib", "-Wl,--no-entry", *[f"-Wl,--export={e}" for e in exports], "-Wl,--stack-first",
             *[f"-Wl,{h}" for h in heap],
             f"-Wl,-z,stack-size={args.stack or 4096}", f"-Wl,--initial-memory={args.memory}",
             "-o", wasm, *args.inputs, os.path.join(LIBC, "libc.a")])
    elif lang == "zig":
        mode = args.opt or "ReleaseSmall"
        stack = args.stack or (16384 if mode in ("Debug", "ReleaseSafe") else 4096)
        # --symbols needs the names of the functions, which ReleaseSmall and
        # -fstrip leave out of the wasm. nicewasm reads nothing else of what
        # -fno-strip keeps, so the .bin is the same either way.
        strip = "-fno-strip" if args.symbols else "-fstrip"
        run([os.environ.get("ZIG", "zig"), "build-exe", "-target", "wasm32-freestanding",
             "-mcpu=generic+tail_call", "-fno-entry", "-rdynamic", "-O", mode, strip, "--stack", str(stack),
             f"--initial-memory={args.memory}", *heap, "--dep", "nice",
             f"-Mroot={args.inputs[0]}", f"-Mnice={os.path.join(RUNTIME, 'nice.zig')}",
             f"-femit-bin={wasm}"])
    else:
        run([os.environ.get("RUSTC", "rustc"), "--target", "wasm32-unknown-unknown",
             "--crate-type", "cdylib", "-C", f"opt-level={args.opt or 's'}", "-C", "panic=abort",
             "-C", "target-feature=+tail-call",
             "-C", "strip=debuginfo", "-C", f"link-arg=-zstack-size={args.stack or 4096}",
             "-C", f"link-arg=--initial-memory={args.memory}",
             *[a for h in heap for a in ("-C", f"link-arg={h}")], "-o", wasm, args.inputs[0]])


def main() -> None:
    ap = argparse.ArgumentParser(description="Builds C, Zig, or Rust sources into a NICE .bin file.")
    ap.add_argument("inputs", nargs="+", metavar="input", help="C, Zig, or Rust source files")
    ap.add_argument("-o", dest="output",
                    help="output file (default: the first input with .bin extension)")
    ap.add_argument("-O", dest="opt", metavar="LEVEL",
                    help="optimization: a clang level (default 2), a Zig mode such as ReleaseSafe "
                    "(default ReleaseSmall), or a rustc opt-level (default s)")
    ap.add_argument("-I", dest="includes", action="append", default=[], metavar="DIR",
                    help="add DIR to the include path (C)")
    ap.add_argument("-D", dest="defines", action="append", default=[], metavar="MACRO[=VALUE]",
                    help="define a macro (C)")
    ap.add_argument("--stack", type=int, metavar="BYTES",
                    help="size of the program's stack in linear memory (default 4096, "
                    "16384 for Zig in Debug or ReleaseSafe)")
    ap.add_argument("--memory", type=int, default=65536, metavar="BYTES",
                    help="initial linear memory (default 65536, one page)")
    ap.add_argument("--no-mpu", action="store_true", help="translate for a system without the math unit")
    ap.add_argument("--inline-fpu", action="store_true", help="pass --inline-fpu to nicewasm")
    ap.add_argument("--no-bounds-checks", action="store_true", help="pass --no-bounds-checks to nicewasm")
    ap.add_argument("--trust-alignment", action="store_true", help="pass --trust-alignment to nicewasm")
    ap.add_argument("--byte-windows", action="store_true", help="pass --byte-windows to nicewasm")
    ap.add_argument("--memory-pages", type=int, metavar="N", help="pass --memory-pages to nicewasm")
    ap.add_argument("--memory-bytes", metavar="BYTES",
                    help="pass --memory-bytes to nicewasm: reserve only the first BYTES bytes of "
                    "the memory, or with auto up to the end of the static data, __heap_base")
    ap.add_argument("--asm", action="append", default=[], metavar="FILE",
                    help="join the NICE assembly FILE after the program, so that it can define "
                    "the functions that the program declares and does not define; repeatable")
    ap.add_argument("--no-trap-report", action="store_true",
                    help="halt silently at a wasm trap, as the default handler does, "
                    "without the message of runtime/trapmsg.nasm")
    ap.add_argument("--monitor", action="store_true",
                    help="build a program that a monitor in ROM loads at 0x40000 and calls, "
                    "and that returns to it (runtime/ABI.md): start with "
                    "runtime/start_wasm_trap_mon.nasm, or start_wasm_mon.nasm with --no-trap-report")
    ap.add_argument("--ram", type=lambda v: int(v, 0), metavar="ADDR",
                    help="build a program whose code runs from a ROM: pass --ram ADDR to "
                    "nicewasm, which puts the words the program writes in RAM from ADDR")
    ap.add_argument("--entries", metavar="ADDR",
                    help="build routines for a host, which loads them at ADDR and calls them "
                    "(runtime/ABI.md): the start-up code is a table of jumps at ADDR, one word "
                    "for each --export in turn, and each starts the module at the first call")
    ap.add_argument("--export", dest="exports", action="append", default=[], metavar="NAME",
                    help="with --entries: a function of the table, which the module exports; repeatable")
    ap.add_argument("--limit", metavar="ADDR",
                    help="fail if the program has a word, reserved ones included, at ADDR or above")
    ap.add_argument("--long", action="store_true",
                    help="pass --long to niceasm, which then writes no quick instruction "
                    "(doc/ISA.md 5.4): for a core or an emulator from before V3.5")
    ap.add_argument("--symbols", action="store_true",
                    help="write the labels to a .sym file next to the output, with the "
                    "functions of the program by name, for niceemu --symbols")
    ap.add_argument("--keep", action="store_true",
                    help="keep the intermediate .wasm, .nasm, and joined .nasm files next to the output")
    args = ap.parse_args()

    lang = language(args.inputs)
    for name, value in (("--stack", args.stack), ("--memory", args.memory)):
        if value is not None and value <= 0:
            sys.exit(f"nicebuild: {name} must be positive, not {value}")
    if lang != "c" and (args.includes or args.defines):
        sys.exit("nicebuild: -I and -D are for C only")
    if args.memory_bytes is not None and args.memory_bytes != "auto" \
            and not re.fullmatch(r"[0-9]+", args.memory_bytes):
        sys.exit(f"nicebuild: --memory-bytes must be auto or a number of bytes, not"
                 f" {args.memory_bytes}")
    if args.memory_bytes is not None and args.memory_pages is not None:
        sys.exit("nicebuild: --memory-bytes and --memory-pages do not go together: a memory"
                 " reserved only in part cannot grow")
    if args.ram is not None and args.monitor:
        sys.exit("nicebuild: --ram and --monitor do not go together: a monitor loads a"
                 " program into RAM")
    if args.ram is not None and args.memory_pages is not None:
        sys.exit("nicebuild: --ram and --memory-pages do not go together: the memory of code"
                 " in a ROM cannot grow")
    entries = address("--entries", args.entries)
    limit = address("--limit", args.limit)
    if entries is None and args.exports:
        sys.exit("nicebuild: --export needs --entries, whose table it adds a function to")
    if entries is not None:
        if not args.exports:
            sys.exit("nicebuild: --entries needs an --export for each function of its table")
        if args.monitor:
            sys.exit("nicebuild: --entries and --monitor do not go together: a program under a"
                     " monitor has one entry, main")
        if args.ram is not None:
            sys.exit("nicebuild: --entries and --ram do not go together: a host loads its"
                     " routines into RAM")
        if args.memory_pages is not None:
            sys.exit("nicebuild: --entries and --memory-pages do not go together: the memory of"
                     " routines is reserved only in part, and cannot grow")
        for i, name in enumerate(args.exports):
            if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", name):
                sys.exit(f"nicebuild: --export {name}: the name gets no label, as it starts with _"
                         " or is not a C identifier")
            if name in args.exports[:i]:
                sys.exit(f"nicebuild: --export {name} is given twice")
        # The whole initial memory after the code is more than a host has
        # room for beside itself, so only its start is reserved.
        if args.memory_bytes is None:
            args.memory_bytes = "auto"
    if limit is not None and args.ram is not None:
        sys.exit("nicebuild: --limit and --ram do not go together: the words that code in a ROM"
                 " writes end at ___wasm_ram_end")
    for path in args.asm:
        if not os.path.isfile(path):
            sys.exit(f"nicebuild: {path}: No such file or directory")
    out = args.output or os.path.splitext(args.inputs[0])[0] + ".bin"
    base = os.path.splitext(out)[0]
    # The output is found out about now, not after the whole build.
    outdir = os.path.dirname(os.path.abspath(out))
    if not os.path.isdir(outdir):
        sys.exit(f"nicebuild: {out}: No such file or directory")
    if not os.access(outdir, os.W_OK):
        sys.exit(f"nicebuild: {out}: Permission denied")
    outputs = [out] + ([base + ".sym"] if args.symbols else [])
    if args.keep:
        outputs += [base + ".wasm", base + ".nasm", base + ".full.nasm"]
    for path in outputs:
        if os.path.exists(path) and not os.access(path, os.W_OK):
            sys.exit(f"nicebuild: {path}: Permission denied")
    python = sys.executable

    need_compiler(lang)
    if lang == "c":
        run(["make", "-s", "-C", LIBC, "libc.a"])

    with tempfile.TemporaryDirectory() as tmp:
        wasm = os.path.join(tmp, "prog.wasm")
        compile_wasm(lang, args, wasm)

        prog = os.path.join(tmp, "prog.nasm")
        cmd = [python, os.path.join(HERE, "nicewasm.py"), "-o", prog]
        if args.no_mpu:
            cmd.append("--no-mpu")
        if args.no_bounds_checks:
            cmd.append("--no-bounds-checks")
        if args.trust_alignment:
            cmd.append("--trust-alignment")
        if args.inline_fpu:
            cmd.append("--inline-fpu")
        if args.byte_windows:
            cmd.append("--byte-windows")
        if args.memory_pages is not None:
            cmd += ["--memory-pages", str(args.memory_pages)]
        if args.ram is not None:
            cmd += ["--ram", str(args.ram)]
        if args.memory_bytes is not None:
            cmd += ["--memory-bytes", args.memory_bytes]
        run(cmd + [wasm])

        # The order of ABI.md: start-up, program, runtime, muldiv, and the
        # float library, float_fpu.nasm, if the program calls it.
        program = read(prog)
        if entries is not None:
            for name in args.exports:
                if name not in exported_functions(program):
                    sys.exit(f"nicebuild: --export {name}: the module exports no function of that name")
            start_code = entries_start(entries, args.exports, not args.no_trap_report)
        else:
            start = ("start_wasm" + ("" if args.no_trap_report else "_trap")
                     + ("_mon" if args.monitor else "") + ".nasm")
            start_code = read(os.path.join(RUNTIME, start))
        parts = [start_code, program, *[read(f) for f in args.asm],
                 read(os.path.join(RUNTIME, "lib.nasm")),
                 read(os.path.join(RUNTIME, "muldiv_soft.nasm" if args.no_mpu else "muldiv_mpu.nasm"))]
        float_nasm = read(os.path.join(RUNTIME, "float_fpu.nasm"))
        if uses_float_library(float_nasm, program):
            parts.append(float_nasm)
        if not args.no_trap_report:
            parts.append(read(os.path.join(RUNTIME, "trapmsg.nasm")))
        if limit is not None:
            parts.append("; The word after the program, for nicebuild.py --limit.\n___program_end\n")
        full = os.path.join(tmp, "full.nasm")
        with open(full, "w", encoding="latin-1", newline="") as f:
            f.write("".join(p if p.endswith("\n") else p + "\n" for p in parts))

        # The program is assembled beside the other files, so that one that
        # passes --limit leaves no output.
        sym = os.path.join(tmp, "full.sym")
        binary = os.path.join(tmp, "full.bin")
        run([python, os.path.join(ROOT, "assembler", "niceasm.py"), "-o", binary,
             *(["--long"] if args.long else []),
             *(["--symbols", sym] if args.symbols or limit is not None else []), full])
        if limit is not None:
            end = program_end(sym)
            if end > limit:
                sys.exit(f"nicebuild: the program ends at 0x{end - 1:08X}, not below --limit"
                         f" 0x{limit:08X}")
        write_output(out, lambda: shutil.copyfile(binary, out))
        if args.symbols:
            write_output(base + ".sym", lambda: write_symbols(sym, program, base + ".sym"))
        if args.keep:
            write_output(base + ".wasm", lambda: shutil.copyfile(wasm, base + ".wasm"))
            write_output(base + ".nasm", lambda: shutil.copyfile(prog, base + ".nasm"))
            write_output(base + ".full.nasm", lambda: shutil.copyfile(full, base + ".full.nasm"))


if __name__ == "__main__":
    main()
