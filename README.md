# nice_cpu

[![CI](https://github.com/MJoergen/nice_cpu/actions/workflows/ci.yml/badge.svg)](https://github.com/MJoergen/nice_cpu/actions/workflows/ci.yml)
[![MEGA65 100 MHz](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/MJoergen/NiceMonMEGA65/main/badge-mega65.json)](https://github.com/MJoergen/NiceMonMEGA65/blob/main/CONTRIBUTING.md#the-timing-badges)
[![Nexys4DDR 90 MHz](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/MJoergen/NiceMonMEGA65/main/badge-nexys4ddr.json)](https://github.com/MJoergen/NiceMonMEGA65/blob/main/CONTRIBUTING.md#the-timing-badges)

An implementation of the NICE processor on an FPGA.

NICE ("NICE Is Charmingly Elegant") is a 32-bit processor designed by
B. Ulmann and described in [two articles (1997, 1999) and a 2004 web
page](doc/REFERENCES.md) with
a Perl emulator. It has sixteen 32-bit registers, word-addressed memory, a
32-bit instruction word with conditional execution on every
instruction, and memory-to-memory operands with pre-decrement, post-increment,
and indexed addressing.

The repository
holds the [specification](doc/ISA.md), an [assembler](assembler),
an [emulator](emulator), a [runtime library](runtime)
with integer and floating-point routines, and a [WebAssembly
translator](translator)
that runs C, Zig, and Rust programs. The [hdl](hdl) directory holds two
different FPGA implementations: the pipelined one, whose design note is
[doc/MICROARCH.md](doc/MICROARCH.md), which is the default, and a simple
multi-cycle one. Both are tested by comparing their traces with the
emulator's, instruction by instruction, and both pass. Formal checks
cover their ports, five stages of the pipeline, the devices, and the
shifter and the ALU for every input.

The core is FPGA-agnostic. This repository has no board top level and no
synthesis for a particular board. An example design for the MEGA65, which
also builds for the Nexys4DDR, lives in the separate
[NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65) repository.

That design is an example, not a dependency: nothing here refers to it in
code or in a gate, and a release does not wait for it. It shows that the
pipelined core meets 100 MHz on the MEGA65, and this repository avoids
changes that would take that away. The Nexys4DDR has a slower part, speed
grade -1, and is checked at 90 MHz. The badges at the top show the result
of the last tag that NiceMonMEGA65 built, not of `main` here: after a new
tag they show the one before until NiceMonMEGA65 follows.
`make -C hdl timing` here checks the core alone against a budget, and
[release/RELEASE.md](release/RELEASE.md) (step 7) says how NiceMonMEGA65
follows a tag.

## The emulator

`niceemu` runs NICE programs on the host. It implements the whole
instruction set of [doc/ISA.md](doc/ISA.md) and the devices of
[doc/DEVICES.md](doc/DEVICES.md): the console, the screen of 80×32
characters with its modes of pixels, up to 640×512, and its sprites, the
keys held down, the math unit, the performance counters, the SD card
controller, the network station's registers, the port for Ethernet
frames, the clock of the time of day, the floating-point unit, the
sound with its sample player, and the random numbers. It is the
reference that the FPGA cores are compared with.
It can:

- run a program until it halts, and print why it stopped, the number of
  steps, and the registers, with memory dumps and the screen if asked;
- print a trace of one line per instruction, in the format that the
  tests of the cores compare;
- show the screen in a window while the program runs, with the keys
  typed into it going to the console, at a set speed or as fast as the
  host can, and play the sound there (a build with `-Dwindow`);
- write the samples of the sound, and those of its sample player, to
  WAV files;
- write the frame that the window would show to a PNG file, at the end
  of a run or for every frame of it, and hold keys at chosen frames, so
  that a run that repeats gives a picture or a video of a game;
- stop at a step limit;
- give a program Ethernet frames from a file or a UDP socket, and send
  its frames to a file or a peer;
- name the label where a program halted or trapped, from the symbols
  file of the assembler;
- serve the debug link of [doc/DEBUG.md](doc/DEBUG.md) over TCP, so that
  a host can load, start, pause, and single-step programs, set
  breakpoints, and read and write the memory, as it does with a board.
  `debugger/nicedbg.py` is the host's debugger on the link
  ([debugger/](debugger/README.md)), and NiceMonMEGA65 also has a
  debugger on the board that uses it.

[emulator/README.md](emulator/README.md) describes its options, memory
map, debug link, and trace format.

## Getting started

### Building the emulator

Each [release](https://github.com/MJoergen/nice_cpu/releases) from V1.2
on has niceemu built for x86_64 Linux, with and without the window, so
you need no Zig to run programs
([emulator/README.md](emulator/README.md#download)). Building it yourself
takes the steps below.

You need Python 3.10 or later and GNU make 4 or later, with coreutils, as on Linux. Zig 0.17 is needed only to build the emulator
([download](https://ziglang.org/download/), or see
[installing Zig](https://ziglang.org/learn/getting-started/)).

**Use Zig 0.17 exactly (tested with 0.17.0).** It is the only supported
version. Zig changes its language and standard library between releases, so
the emulator is unlikely to build with a newer or older version. On the
download page, pick 0.17.0 rather than the latest release or master.

To build the emulator, run this in the top directory:

    make -C emulator build

This writes `emulator/zig-out/bin/niceemu`.
[CONTRIBUTING.md](CONTRIBUTING.md) says how to run the tests.

### Worked example

[doc/intro/examples/hello.nasm](doc/intro/examples/hello.nasm) prints a
string on the console with a subroutine:

    SP              .EQU    R13
    CONSOLE         .EQU    0xFFFFFF00

                    MOVE    SP, 0x1000      ; set up the stack
                    MOVE    R1, TEXT        ; the argument: the string's address
                    CALL    PUTS            ; call the subroutine
                    MOVE    @CONSOLE, 10    ; a newline
                    HALT

    ; PUTS prints the string at R1. The string ends with a 0 word.
    PUTS            MOVE[M] R2, @R1++       ; next character, and set Z if it is 0
            ?Z      RET                     ; at the end: return
                    MOVE    @CONSOLE, R2    ; print the character
                    JMP     PUTS            ; and loop

    TEXT            .ASCII_L 'Hello, NICE!'

Assemble it into `hello.bin` with `niceasm`, the assembler, and run it on
the emulator:

    $ assembler/niceasm.py -o hello.bin doc/intro/examples/hello.nasm
    $ emulator/zig-out/bin/niceemu hello.bin
    Hello, NICE!
    Halted (HALT) after 55 steps, PC=00000008
    R0  00000000 R1  00000019 R2  00000000 R3  00000000
    R4  00000000 R5  00000000 R6  00000000 R7  00000000
    R8  00000000 R9  00000000 R10 00000000 R11 00000000
    R12 00000000 R13 00001000 R14 09000000 R15 00000008

The first line is the program's output on the console. Then the
emulator says why the program stopped, after how many steps, and shows
the registers. The exit status is 0 after `HALT`.

`--trace` shows what each instruction did, and `-n` stops the program
after a number of steps. These are the first four, up to the first
character that `PUTS` reads:

    $ emulator/zig-out/bin/niceemu --trace -n 4 hello.bin
    00000000 0d1a1000 R13=00001000
    00000001 00005800 R1=0000000c
    00000003 0cc00004 R13=00000fff R15=00000008 [00000fff]=00000004
    00000008 0200b080 R1=0000000d R2=00000048
    Stopped at the step limit after 4 steps, PC=00000009
    ...

Each line has the address and the word of an instruction, and then what
it changed: registers, and memory in brackets. The third line is the
call: it pushes the return address, 4, onto the stack, and jumps to
`PUTS` at 8. The exit status is 3 at the step limit.

`--dump` shows memory after the halt, here the string at `TEXT`, one
character in each word and a 0 word at the end:

    $ emulator/zig-out/bin/niceemu --dump 0xc:16 hello.bin
    ...
    0000000c: 00000048 00000065 0000006c 0000006c 0000006f 0000002c 00000020 0000004e
    00000014: 00000049 00000043 00000045 00000021 00000000 00000000 00000000 00000000

`niceemu --help` lists the other options, and
[emulator/README.md](emulator/README.md) describes them.

### Worked example with the window

[doc/intro/examples/keys.nasm](doc/intro/examples/keys.nasm) writes a
title on the screen, and then echoes the keys typed into the window on
row 2, with a blinking cursor. Backspace deletes, and Enter ends the
program. The window needs a build of niceemu with SDL, which `make
window` fetches and builds. The first such build takes a couple of
minutes more, to download and compile SDL. This happens only once;
later builds take SDL from the Zig cache.

    $ make -C emulator window
    $ assembler/niceasm.py -o keys.bin doc/intro/examples/keys.nasm
    $ emulator/zig-out/bin/niceemu --window keys.bin

![The window after typing Hello, NICE!](doc/window.png)

The window shows the title in yellow on blue, and the cursor on row 2.
After Enter, the cursor goes away and the window stays, with the last
screen, until it is closed.

Each screen word holds a character in bits 7..0 and its colors above
them, the background in bits 31..20 and the foreground in bits 19..8,
4 bits each of red, green, and blue. So the program adds the color to
each character before it writes the word:

    TITLE_COLOR     .EQU    0x00FFF000      ; yellow (0xFF0) on blue (0x00F)
    ...
                    ADD     @R3++, R2, TITLE_COLOR  ; add the colors, and write

The screen starts at `0xFFFF0000`, 80 words per row, so row 2 starts at
`0xFFFF00A0`. The window draws the cursor from three words: its state
at `0xFFFFFF80`, where `0x60` shows it blinking, its column, and its
row. The cursor swaps the colors of its cell, so the program keeps a
white space under it. On a cell never written, black on black, it would
not show.

With the window, a read of the console returns 0 while no key waits,
and otherwise the key's byte with bit 8 set. So the program reads in a
loop, and masks the byte:

    KEY             MOVE[M] R2, @CONSOLE    ; read: 0 if no byte waits, else the
            ?Z      JMP     KEY             ; byte with bit 8 set; none: again
    ...
                    AND     R2, R2, 0xFF    ; the byte alone
                    CMP     R2, 13          ; Enter gives CR
            ?Z      JMP     DONE

The program runs without the window too, with its input from a file.
`--color` then prints the screen with its colors after the halt, as the
test of `doc/intro` does:

    $ emulator/zig-out/bin/niceemu --color -i doc/intro/examples/keys.txt keys.bin

[doc/DEVICES.md §1](doc/DEVICES.md#1-console-screen-and-read-counter)
describes the screen, the cursor, and the keys.

## Toolchain

The host tools are `niceasm`, the assembler, `nicedis`, the
disassembler, `niceemu`, the emulator, `nicedbg`, the debugger on the
debug link, `nicewasm`, the wasm translator, and `nicebuild`, which
builds a C, Zig, or Rust file into a `.bin` file in one step:

    translator/nicebuild.py -o prog.bin prog.c

There is no linker: a program is assembly files joined with `cat` and
assembled at once. No compiler targets NICE directly, so compiled code
reaches NICE through WebAssembly. [doc/TOOLCHAIN.md](doc/TOOLCHAIN.md)
gives the build steps, how the tools use each other, and the compilers
and host tools they need.

## The specification

[doc/ISA.md](doc/ISA.md) covers the programmer's model, the instruction
format, conditional execution, addressing modes, execution, flags,
why it has no interrupts, reset, memory, the I/O range, software conventions, the assembler syntax, and the `.bin` object format. Where the [sources](doc/REFERENCES.md) disagree, it follows this
order:

1. The intended behavior of the 2004 emulator `NICE.pm` and web page (not
   its bugs).
2. The 1999 and 1997 articles.
3. QNICE, the 16-bit descendant of NICE, as implemented in
   [MJoergen/qnice_cpu](https://github.com/MJoergen/qnice_cpu), for anything
   the NICE sources leave open, such as the shift count.

Appendix B of ISA.md lists every place where the specification departs from
a source.

## Contents

| Path | What it is |
|---|---|
| [doc/](doc/README.md) | The specification, [ISA.md](doc/ISA.md), and the other documents: the I/O devices ([DEVICES.md](doc/DEVICES.md)), the toolchain ([TOOLCHAIN.md](doc/TOOLCHAIN.md)), the design note for the pipelined core, the sources, the history, the reviews, and a beginner's introduction in slides. |
| [assembler/](assembler/README.md) | `niceasm`, the assembler, and `nicedis`, the disassembler: Python 3 scripts with no dependencies. |
| [emulator/](emulator/README.md) | `niceemu`, the emulator, written in Zig. |
| [debugger/](debugger/README.md) | `nicedbg`, an interactive debugger on the debug link of the emulator or a board, and `nicelink`, the link for other host tools. |
| [runtime/](runtime/README.md) | The start-up code and runtime library for C and wasm programs, and a small C library. [ABI.md](runtime/ABI.md) gives the C ABI: registers, calls, the stack, and the runtime library's conventions. |
| [translator/](translator/README.md) | `nicewasm`, which translates WebAssembly into NICE assembly. [WASM.md](translator/WASM.md) says how WebAssembly maps to NICE, and [DESIGN.md](translator/DESIGN.md) how `nicewasm` does it. |
| [bench/](bench/README.md) | A benchmark of translated code: six kernels with known results, timed with the performance counters, the same benchmark written by hand, Dhrystone, and CoreMark. |
| [demo/](demo/README.md) | The demo: a typewriter, the key codes, the font and colors, the performance counters, a game, and a self-test, which runs in `niceemu --window` and which a board keeps in its ROM. |
| [hdl/](hdl/README.md) | The FPGA implementation in VHDL: a multi-cycle core and a pipelined core, the memory model and trace writer they are tested with, and the formal checks. |
| [release/](release/README.md) | `release.py`, which scripts the mechanical parts of [RELEASE.md](release/RELEASE.md). |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to run the tests, what they cover, and the rules a change follows. |
| [RELEASE_NOTES.md](RELEASE_NOTES.md) | The changes in each release, newest first. |

## License

The code and the documents are under the [MIT license](LICENSE),
`mchess.c` included, but for these:

- **Dhrystone 2.1** in `bench/dhrystone/` is R. P. Weicker's, and its
  files state no terms (bench/README.md, Dhrystone).
- **CoreMark** in `bench/coremark/` is EEMBC's, under the Apache License
  2.0 and the trademark agreement of its `LICENSE.md` (bench/README.md,
  CoreMark).
- **The three 2004 example programs** (`count`, `replicate`, and
  `print`), their sources and their `.bin` files in `assembler/test/`,
  are by B. Ulmann and T. Kratz (see [doc/REFERENCES.md](doc/REFERENCES.md)).
- **The font of the emulator's window**, `emulator/src/font.zig`, is
  generated from Spleen 16×32, under the BSD 2-Clause license in
  `emulator/font/LICENSE.spleen`. The four diagonal arrows at `0x96` to
  `0x99` are not Spleen's, and are drawn by `emulator/font/gen_font.py`.
- **SDL 3**, which a build with `-Dwindow` compiles in, is under the zlib
  license.
- **Math functions of the C library**, in `runtime/libc/src/math/`:
  `frexp`, `modf`, `fmin`, and `fmax` are musl's, under musl's MIT
  license, in `COPYRIGHT` there (runtime/README.md, Math functions). The
  C library's
  `floatscan.c` and the float conversions of its `printf.c` are musl's
  too, both changed.
- **The sequences of the FPU's functions**, `emulator/test/fpu_seq.py`
  and the two tables written from it, `emulator/src/fpu_seq.zig` and
  `hdl/src/fpu_seq_pkg.vhd`, follow C code of fdlibm, FreeBSD, and musl
  operation by operation, with its constants. What they have of that
  code is under Sun's notices and musl's MIT license, which the header
  of `fpu_seq.py` gives.
- **The model of the sound**, `emulator/test/opm_model.py`, follows
  ymfm by Aaron Giles step by step, and three of the tables of
  `emulator/test/opm_tables.py` are ymfm's data. The emulator's
  `emulator/src/opm.zig` and the FPGA implementation's
  `hdl/src/opm_engine.vhd` follow the model, and
  `emulator/src/opm_tables.zig` and `hdl/src/opm_tables_pkg.vhd` are
  written from the tables. What they have of ymfm is under its BSD
  3-Clause license, which the header of `opm_tables.py` gives.

The archives of a release have the notices of the font, of the FPU's
sequences, and of the sound's model in `licenses/`, beside niceemu,
which has all three, and those of SDL with the window
([emulator/README.md](emulator/README.md#download)).
