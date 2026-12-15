# Contributing

This file is for anyone who changes the repository: how to run the
tests, what they cover, and the rules a change follows.

## Running the tests

The tests need what [building the emulator](README.md#building-the-emulator) needs:
Python 3.10 or later, GNU make 4 or later with coreutils, and Zig 0.17
exactly. They run in a git checkout: those of the assembler and of the
documents ask git for the files of the repository, so they fail in the
source archive of a release. All the tests but those of the assembler and the documents run
programs on the emulator, so they build it first. The `.wasm` files the
tests translate are checked in, so the tests need no C, Zig, or Rust
compiler for wasm. The tests of the cores need GHDL.
[doc/TOOLCHAIN.md](doc/TOOLCHAIN.md) lists the other host tools and what
needs them.

    make                              # list the top-level targets
    make test                         # all of the tests below, in parallel (stops at once without GHDL)

    cd assembler && make test         # test the assembler
    cd emulator && make test          # build and test the emulator
    cd debugger && make test          # test the debugger and the link on the emulator
    cd runtime && make test           # test the start-up code and runtime library
    cd translator && make test        # test the wasm translator
    cd bench && make test             # run the benchmark on the emulator and check its results
    cd demo && make test              # run the demo on the emulator and compare its screens
    cd hdl && make test               # test both cores (needs GHDL)
    cd doc/intro && make test         # run the example programs of the introduction, and check the README's
    cd doc && make test               # check the section references and links of the documents

`make -C emulator window-test` builds the emulator with its window, SDL
compiled from source, and tests it on SDL's dummy video driver, and its
sound on SDL's dummy and disk audio drivers. It is not
in `make test`, as its build replaces the emulator that the other tests
run ([emulator/README.md](emulator/README.md#window)).
`make -C emulator dist` builds the two emulators of a release, with and
without the window, and runs the tests on each
([emulator/README.md](emulator/README.md#download)).

Each directory with Python in it also has `make typecheck`, which runs
`mypy --strict`. The README of each directory lists its other targets,
such as the long simulations and the formal checks of `hdl/`. Run the
relevant `make test` after every change. GitHub Actions runs every
`make test` and `make typecheck`, `make window-test`, `make ymfmcheck`,
the document
checks, `make programs` on both cores, `make lint`, `make formal`, and
`make pdfcheck` on each push, and `make -C emulator dist` on each tag.

## What the tests cover

The first test vectors are the three example programs from 2004
(`count`, `replicate`, and `print`). The assembler reproduces their
original `.bin` files byte for byte, with `--long`, as they have no quick
instructions, and the emulator's results for them
were checked by hand. Both tools also have probe programs for single
rules of the ISA and a script that checks every error message.
`emulator/test/cputest.nasm` checks the whole instruction set by itself,
but for the quick instructions, which `emulator/test/quick.nasm` checks,
and both are meant for the FPGA core as well.

## Rules

**The specification comes first.** [doc/ISA.md](doc/ISA.md) is
authoritative for all code here. A change of behavior starts in ISA.md,
and the code follows the specification, never the reverse. Departures
from the sources go in ISA.md Appendix B.

**Every bug fix or new rule gets a test:** an `errors.py` case, a line in
`assembler/test/encoding.nasm`, or an emulator probe with a hand-checked
`.expected` file. Never generate an `.expected` or `.bin` file by copying
tool output without checking it. The 2004 example `.bin` files are
original `NICE.pm` output; do not change them.

**Open items, undecided questions, and ideas go in GitHub issues**, not
in files or code comments. Label
them `bug`, `enhancement`, `documentation`, `question`, or `idea`, with
the milestone of the next release when planned.
[doc/review/decisions.md](doc/review/decisions.md) lists what was decided
against.

**The cores.** Nothing in this repository depends on
[NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65), and no
release waits for it. The pipelined core meeting 100 MHz on the MEGA65 is
a goal to keep: a change under `hdl/src/pipe_*` that touches the paths of
`timing_groups.rpt` needs `make -C hdl timing` before and after, with
both figures in the commit message. One run varies with placement by more
than a small change: a difference smaller than the range of `SPREAD` in
`hdl/test/timing_budget.py` is noise, so for a small change run
`make -C hdl timing-spread` before and after, and compare the medians.
`timing_budget.py` holds the budget; a miss warns and never fails
([release/RELEASE.md](release/RELEASE.md#timing)). The FPU of DEVICES.md
§11 is built beside the core, and must keep 100 MHz too: a change under
`hdl/src/fpu*` that touches the paths of its `timing_groups.rpt` needs
`make -C hdl timing UNIT=fpu` before and after, with both figures in
the commit message, and for a small change the medians of
`make -C hdl timing-spread UNIT=fpu`. The sound of DEVICES.md §12 is
built beside the core as well, and a change under `hdl/src/opm*` needs
`make -C hdl timing UNIT=opm` before and after, with both figures in
the commit message, and so does a change of its sample player,
`hdl/src/pcm.vhd`, with `UNIT=pcm`. VHDL follows [hdl/CODING_STYLE.md](hdl/CODING_STYLE.md), which
`make -C hdl lint` checks.

**Python** uses the standard library only and is `mypy --strict` clean.

**Zig** is laid out by `zig fmt`. `make -C emulator test` checks it, and
`zig fmt emulator/src` fixes it.

**NICE assembly** (`.nasm` files, listings in documents, and the output
of generators) is laid out in columns, with spaces only and no tabs: the
label in column 0, the condition in column 8, the mnemonic in column 16,
the operands in column 24, and the comment in column 40. A label of 8 or
more characters goes on a line of its own. `assembler/nicefmt.py --write`
fixes a file, and `make test` checks every `.nasm` file. Listings in
documents and strings in Python are not checked. The labels of a short
loop, up to some 10 instructions, are anonymous (`:`, `:-`, and `:+`,
ISA.md §10.1), unless something else names them, such as a test by its
symbol. Names are for the places reached from afar. The beginner's
slides in `doc/intro/` keep their names, and so do the 2004 examples.
A routine of the runtime library or of the hand-written benchmarks has
`.ALIGN 2` before its entry and before the head of each of its loops, by
the rule of [runtime/ABI.md](runtime/ABI.md), which `make test` checks in
those files.

**Documents.** Keep the READMEs in sync with the tools' options, formats,
and error behavior. Write plain, short sentences, with the Oxford comma
("a, b, and c"). The documents say only what is true now;
[doc/HISTORY.md](doc/HISTORY.md) says what used to be true.
[RELEASE_NOTES.md](RELEASE_NOTES.md) gets a section for every new tag,
with the user-visible changes by component.
Use American spelling everywhere, in documents, comments, and identifiers
("behavior", "color", "analyze", "labeled", "gray").

**Branches.** `main` is the last release, and stays at its tag until the
next one. The work for the next release is on the branch `dev-V<next>`,
named after that release, so a change starts from it, not from `main`. A
release starts by moving `main` forward to it
([release/RELEASE.md](release/RELEASE.md)). GitHub acts on a "Closes #N"
only once `main` has the commit, so an issue that a commit of the branch
closes is closed by hand.

**Commit messages** follow the 50/72 style: the subject, prefix included,
is at most 50 characters, a blank line follows it, and the body is
wrapped at 70 characters per line. The subject starts with the part it
changes: `niceasm:`, `niceemu:`, `nicedbg:`, `runtime:`, `nicewasm:`, `nicecc:`,
`nicehdl:`, `bench:`, `demo:`, `release:`, `intro:`, `doc:`, `ISA:`, or `Review:`.
