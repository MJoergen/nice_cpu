# NICE runtime library

The start-up code and the runtime routines that compiled C code and
translated wasm code call. They follow the C ABI of
[ABI.md](ABI.md).

Which section to read: for a C program, [C library](#c-library); for a
Zig or Rust program, [Zig and Rust](#zig-and-rust); and for a program in
assembly, [Files](#files), [Joining a program](#joining-a-program), and
the routines it can call under [Routines](#routines) and [Device
routines](#device-routines). `nicebuild.py` of the translator joins a C,
Zig, or Rust program by itself ([translator README](../translator/README.md)).

## Files

| File | What it is |
|---|---|
| `start.nasm` | Start-up code for a program without a wasm module. |
| `start_wasm.nasm` | Start-up code for a program with a wasm module. It calls `___wasm_start` before `main`. |
| `start_wasm_trap.nasm` | `start_wasm.nasm` with its trap vector holding the trap report below. |
| `start_mon.nasm`, `start_wasm_mon.nasm`, `start_wasm_trap_mon.nasm` | The same three for a program that a monitor in ROM runs (ABI.md, "Programs under a monitor"): at `0x40000`, the RAM's first word, on the monitor's stack, with the monitor's putc routine in `___putc_vector`, and returning to the monitor instead of halting. |
| `lib.nasm` | The runtime routines in assembly, except those below. It holds no word that is written: the vectors it jumps through are in the start-up files. |
| `trapmsg.nasm` | The trap report below. It goes after `lib.nasm`, and only with start-up code whose trap vector holds it: `start_wasm_trap.nasm`, `start_wasm_trap_mon.nasm`, or that of routines for a host (Joining a program). |
| `devices.nasm` | The names of the screen's modes, the palettes, the sprites, the keys held down, and the joysticks, with the values of `nice.h`, `.EQU`s with no code, which a program joins as `colors.nasm`. |
| `colors.nasm` | The names of the screen's colors (below), `.EQU`s with no code. A program that wants them joins it, before or after itself. `lib.nasm` does not have them, as the demo and other programs do not join it. |
| `muldiv_mpu.nasm` | The routines that the math unit of DEVICES.md §2 does: `__mul`, `__div`, `__mod`, `__udiv`, `__umod`, and their `64` versions, the bit counts `__clz`, `__ctz`, and `__popcnt`, and `_nice_isqrt64`, with the math unit. |
| `muldiv_soft.nasm` | The same routines in software, for a system without the math unit. |
| `float_fpu.nasm` | The float library: the float routines and the functions of `math.h`, with the FPU of DEVICES.md §11 (see below). |
| `libc/` | A small C library (see below). |
| `nice.zig`, `nice.rs` | The device routines, console output, and a heap for Zig and Rust (see below). |

## Joining a program

There is no linker. A program is one assembly file, made by joining these
files with `cat`, in this order:

1. One start-up file: `start.nasm`, `start_wasm.nasm`, or
   `start_wasm_trap.nasm`, or its `_mon` version for a program under a
   monitor. Routines that a host calls (ABI.md, "Routines for a host")
   have no file here: their start-up code holds their names, so
   `nicebuild.py --entries` writes it.
2. The program's own files, in any order: hand-written assembly files,
   compiled units (ABI.md), and the translated wasm module, if there is
   one.
3. `lib.nasm`.
4. `muldiv_mpu.nasm`, or `muldiv_soft.nasm` for a system without the math
   unit and for a program translated with `--no-mpu`.
5. `float_fpu.nasm`, if the program uses floats or a function of
   `math.h` that it holds.
6. `trapmsg.nasm`, with `start_wasm_trap.nasm`,
   `start_wasm_trap_mon.nasm`, or the start-up code of routines for a
   host, unless they are built with `--no-trap-report`.

A `JMP` or a `CALL` to a label reaches 2²⁰ words either way (ISA.md
§5.3), and niceasm reports a target that is farther. A translated
module ends with its memory, so a hand-written file on one side of a
memory of 2¹⁹ words or more reaches a label on the other side, such as
`_exit` of the start-up code from a file after the module, with
`MOVE R15, label` and the long call of ABI.md. nicewasm does the same
for the module's calls of the library
([translator README](../translator/README.md), Supported features).

For example:

    cat runtime/start.nasm prog.nasm runtime/lib.nasm runtime/muldiv_mpu.nasm > full.nasm
    assembler/niceasm.py full.nasm
    emulator/zig-out/bin/niceemu full.bin

The start-up code sets SP to `0xFFFFFF00`, calls `_main` with R1 = 0 and
R2 = 0 (no `argc` or `argv`), and halts with `main`'s result in R1. Each
start-up file also defines `_exit`, the C library's `exit`: in these
three, the `HALT` after `main`. The `_mon` versions are for a program that
a monitor in ROM, such as the one that
[NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65) has, loads at
`0x40000` and calls with R1 = its putc routine or 0, R2 = `argc`, and
R3 = `argv`: they leave SP as the monitor set it, store a nonzero R1 in
`___putc_vector`, pass `argc` and `argv` to `main`, and return to the
monitor with `main`'s result in R1 instead of halting, and their `_exit`
restores SP and returns the same way. The start-up files are the only ones
that use `.ORG`. Each also defines the two vectors that `lib.nasm` jumps
through, `___wasm_trap_vector` and `___putc_vector` (below), so that a
system whose code runs from a ROM, with start-up code of its own, can put
them in its RAM (ABI.md, Start-up).

## Routines

| Label | Result in R1 | Changes |
|---|---|---|
| `__mul` | R1 × R2, the low 32 bits. Serves signed and unsigned operands. | R2, R3 |
| `__div`, `__mod` | Signed R1 / R2 and R1 % R2, rounding toward zero. | R2–R6 |
| `__udiv`, `__umod` | Unsigned R1 / R2 and R1 % R2. | R3–R6 |
| `__clz`, `__ctz` | The number of leading or trailing 0 bits in R1, 32 for 0. | R2 |
| `__popcnt` | The number of 1 bits in R1. | R2 |
| `_nice_isqrt64` | floor(√(R1:R2)), unsigned, as `ISQRT64_Q` of DEVICES.md §2. | R2–R6 |

`_nice_isqrt64` has a C name, `nice_isqrt64`, so that a wasm module can
import it from `env` (WASM.md), as `nice.h` of the C library does for a
C program. It and the other routines of the first table are in the muldiv
files, since the math unit computes them too.

The `long long` routines take their operands in R1:R2 and R3:R4, and
return the result in R1:R2, each pair low word first (ABI.md):

| Label | Result in R1:R2 | Changes |
|---|---|---|
| `__mul64` | R1:R2 × R3:R4, the low 64 bits. Serves signed and unsigned operands. | R3–R6 |
| `__div64`, `__mod64` | Signed R1:R2 / R3:R4 and R1:R2 % R3:R4, rounding toward zero. | R3–R6 |
| `__udiv64`, `__umod64` | Unsigned R1:R2 / R3:R4 and R1:R2 % R3:R4. | R5, R6 |
| `__clz64`, `__ctz64` | The number of leading or trailing 0 bits in R1:R2, 64 for 0. | none |
| `__popcnt64` | The number of 1 bits in R1:R2. | R3, R4 |

A routine may change R1–R6 and the flags, as ABI.md allows. The tables list
what each one actually changes in `lib.nasm` and `muldiv_soft.nasm`.
`__clz64`, `__ctz64`, and `__popcnt64` are in `lib.nasm`, and call
`__clz`, `__ctz`, and `__popcnt`, so `lib.nasm` needs one of the muldiv
files. The
versions in `muldiv_mpu.nasm` change less: R5 for `__mul64`, nothing
besides the result for the others, and not the flags. They change the
operands of the math unit.

A program contains exactly one of the muldiv files. `muldiv_mpu.nasm` needs
the math unit, which the emulator and the FPGA core have. It also defines
the labels `__mpu.a`, `__mpu.b`, and so on, for the words of the math
unit, and translated code that uses the math unit needs them (see
[translator/README.md](../translator/README.md), `--no-mpu`). A program
translated with `--no-mpu` must use `muldiv_soft.nasm`.

Some labels are not C routines: the `__mpu.` names above, the `__nice.`
names in `lib.nasm`, which give the devices' addresses, the blank of
the screen, and the two tables of the default palette,
`__udivmod` and `__udivmod64` in
`muldiv_soft.nasm`, the unsigned divisions that the division routines
share, `___console_putc` in `lib.nasm`, `_exit`, `___putc_vector`, and
`___wasm_trap_vector` in the start-up files and `___exit.sp` in the `_mon`
ones, the `___entry.` and `___entries.` names and `___program_end` in
the start-up code of routines for a host, which `nicebuild.py` writes
(ABI.md), and
`___trap_report` and the `___trap.` names in `trapmsg.nasm`. Every label is global in the joined
program (ABI.md), so no other file may define these names either.

Division by zero is undefined in C, so the division routines return some
value for it and do not trap. The wasm translator checks for 0 before it
calls them. In `muldiv_mpu.nasm` the quotient is all ones and the
remainder the dividend (DEVICES.md §2). `muldiv_soft.nasm` gives the same,
except that `__div` and `__div64` give 1 for a negative dividend. The most
negative number divided by −1 gives the most negative number.

The comments in the files give the number of steps each routine takes.
The division routines take the same number for all operands of one sign,
for example 292 steps for `__udiv` in `muldiv_soft.nasm` and 839 for
`__udiv64`. `__mul64` in `muldiv_soft.nasm` and the counting routines take
longer the more bits their operand has. In `muldiv_mpu.nasm`, the one-word
multiply and divide routines and `_nice_isqrt64` take 4 steps each, the
bit counts 3, `__mul64` 10, and the divide routines of `long long` 7.

The wasm traps of WASM.md jump through the start-up code's vector to
`lib.nasm`'s default handler:

| Label | What it is |
|---|---|
| `___wasm_trap_vector` | The word of the start-up code that wasm traps jump through. It starts as `___wasm_trap`, or as `___trap_report` in `start_wasm_trap.nasm`, in `start_wasm_trap_mon.nasm`, and in the start-up code that `nicebuild.py --entries` writes for routines for a host. |
| `___wasm_trap` | The default handler: the reserved control word `0x0FE00000`. It halts with the trap's code in R1 and address in R2. The emulator exits with status 2, not 0 as after `HALT`. |

**The trap report.** The default handler halts without a word.
`trapmsg.nasm` has `___trap_report`, a handler that first writes a line
to the console and then jumps to `___wasm_trap`:

- `nicebuild.py` installs it unless given `--no-trap-report`. By hand, a
  program joins `trapmsg.nasm` after the other files and starts with
  `start_wasm_trap.nasm`, which is `start_wasm.nasm` with
  `___wasm_trap_vector` starting as `___trap_report`, or with
  `start_wasm_trap_mon.nasm` under a monitor.
- The line is such as `trap 2: memory access out of bounds at 00003dc9`,
  with the code of R1 and the address of R2, a NICE address, naming the
  trap as `niceemu --symbols` does (a code above 9 is `trap ?: unknown
  trap`). It prints with `nice_print` and `nice_putc`, so through
  `___putc_vector` (below), and under a monitor on the monitor's output.
  With `niceasm.py --symbols` or `nicebuild.py --symbols`, and `niceemu
  --symbols`, the emulator also names the function.
- The processor still halts at `___wasm_trap`, with R1 and R2 as the trap
  left them, and the emulator still exits with status 2. The report uses
  R9, R10, and R11, the routine behind the vector may change R3–R6 and the
  flags, and it uses the stack at SP, so after a stack overflow it may
  fail itself.

## Device routines

`lib.nasm` also has the device routines of ABI.md, for the console,
the performance counters, the emulator's character screen, the frame
counter, the bitmap mode, the high-resolution mode, the sprites, and the
keys held down. Programs call them instead of using the devices'
addresses. They are C functions, so their labels are their C names with `_` in front.

| Label | C declaration | What it does | Changes |
|---|---|---|---|
| `_nice_putc` | `void nice_putc(int c)` | Writes bits 7..0 of R1 through `___putc_vector` (below). | none, or what the routine behind the vector changes |
| `_nice_getc` | `int nice_getc(void)` | Waits for the next input byte and returns it, 0 to 255, or −1 once the line's input has ended (DEVICES.md §1). | flags |
| `_nice_pollc` | `int nice_pollc(void)` | Like `nice_getc`, but returns −2 at once if no byte is waiting. | flags |
| `_nice_print` | `void nice_print(const char *s)` | Writes the string at R1, one character per word, up to its first 0 word, with no newline, through `___putc_vector`. | R1, flags, and what the routine changes |
| `_nice_cycles` | `unsigned long long nice_cycles(void)` | R1:R2 = the cycle counter. | none |
| `_nice_instructions` | `unsigned long long nice_instructions(void)` | R1:R2 = the instruction counter. | none |
| `_nice_screen_put` | `void nice_screen_put(int col, int row, int c)` | Writes R3 to column R1, 0 to 79, of row R2, 0 to 31. | R2, R4 |
| `_nice_screen_clear` | `void nice_screen_clear(void)` | Writes `0x000FFE20`, a blank in white on black without the underline of DEVICES.md §1.1, to each of the screen's 2560 words, so that a cursor shows on it. | R1, flags |
| `_nice_frame_wait` | `unsigned nice_frame_wait(void)` | Waits for the frame counter at `0xFFFFFF10` to change (DEVICES.md §1.11), and returns its new count in R1. | R2, flags |
| `_nice_bitmap_copy` | `void nice_bitmap_copy(const void *frame)` | Copies the 20480 words from R1 to the screen of the bitmap mode (DEVICES.md §1.12), 16 to a pass of its loop, in 23043 steps. | R1–R3, flags |
| `_nice_palette_default` | `void nice_palette_default(void)` | Loads the palette at `0xFFFD2000` with the colors of RGB 3-3-2 (DEVICES.md §1.12), in 3586 steps. | R1–R4, flags |
| `_nice_hires_copy` | `void nice_hires_copy(const void *frame)` | Copies the 40960 words from R1 to the screen of the high-resolution mode (DEVICES.md §1.13), with the loop of `_nice_bitmap_copy`, in 46084 steps. | R1–R3, flags |
| `_nice_palette_hires` | `void nice_palette_hires(void)` | Loads the first 16 colors of the palette, those of the high-resolution mode: 0 to 14 are the colors of `colors.nasm` in their order, from black to dark blue (Screen colors, below), and 15 is orange, `0xFF8800`. The others stay. 50 steps. | R1, flags |
| `_nice_row_palettes_copy` | `void nice_row_palettes_copy(const unsigned *palettes)` | Copies the 512 words from R1, the palette of each row of the high-resolution mode, 0 to 15, to the table at `0xFFFD3000` (DEVICES.md §1.13), in 580 steps. | R1–R3, flags |
| `_nice_sprites_on` | `int nice_sprites_on(unsigned mode)` | Writes R1 with bit 8 set to the mode word and reads it back (DEVICES.md §13.3). R1 = 1 if it kept it, the sprites shown in mode R1; or else writes R1 alone, and R1 = 0. R1 must be a mode that the system has: with bit 9 on a system without the attributes it returns 0, sprites or not, so a program finds the attributes first (DEVICES.md §1.10). 6 or 7 steps. | R2, flags |
| `_nice_sprite_move` | `void nice_sprite_move(int n, int x, int y)` | Puts sprite R1 at x = R2 and y = R3, bits 15..0 of each, with one store. | R1–R3 |
| `_nice_sprite_show` | `void nice_sprite_show(int n, int b)` | Shows sprite R1 with bitmap R2, 0 to 127, ORed with the bits 13..8 of the control word: mirror x, mirror y, magnify x, magnify y, behind, and 8 bits a pixel, and with a width in bits 20..14 and a height in bits 27..21 (DEVICES.md §13.1). A system keeps those that it has. | R1, R2 |
| `_nice_sprite_hide` | `void nice_sprite_hide(int n)` | Hides sprite R1. | R1 |
| `_nice_sprite_bitmap` | `void nice_sprite_bitmap(int b, const unsigned *bitmap)` | Copies the 128 words from R2 to bitmap R1, 0 to 127, in 164 steps. An image of 8 bits a pixel takes two calls, for an even bitmap and the next. | R1–R3, flags |
| `_nice_sprite_palette` | `void nice_sprite_palette(int n, const unsigned *colors)` | Copies the 16 colors from R2 to the palette of sprite R1, in 28 steps. | R1–R3, flags |
| `_nice_keys_present` | `int nice_keys_present(void)` | Writes 0 to the signature of the keys held down at `0xFFFC0008` and reads it back (DEVICES.md §14.3). R1 = 1 if it reads `0x4B455953`, or else 0. 5 steps. | flags |
| `_nice_key_down` | `int nice_key_down(int id)` | R1 = 1 while the key with the USB HID usage ID R1, 0 to 255, is held, bit R1 mod 32 of the word at `0xFFFC0000` + R1 / 32, or else 0 (DEVICES.md §14.1). 5 steps. | R2 |
| `_nice_joys_present` | `int nice_joys_present(void)` | Writes 0 to the signature of the joysticks at `0xFFFC0012` and reads it back (DEVICES.md §14.3). R1 = 1 if it reads `0x4A4F5953`, or else 0. 5 steps. | flags |
| `_nice_joy` | `unsigned nice_joy(int n)` | R1 = the word of joystick R1, 1 or 2, at `0xFFFC0010` + R1 − 1: bit 0 up, 1 down, 2 left, 3 right, and 4 fire, each 1 while it is held (DEVICES.md §14.1), or 0 for any other R1. 5 steps. | flags |

From assembly, for example:

                    MOVE    R1, text
                    CALL    _nice_print
                    ...
text    .ASCII_L 'Hello'

`___putc_vector` is the word of the start-up code that `_nice_putc` jumps
through, and that `_nice_print` calls through for each character, with its pointer in R7
across the calls. It starts as `___console_putc`, which writes bits 7..0
of R1 to the console and changes nothing. The start-up code of a program
under a monitor stores the monitor's putc routine in it (ABI.md), and an
assembly program may store a routine of its own, which follows the C ABI,
takes the character in bits 7..0 of R1, and may change R1–R6 and the
flags, as `_nice_putc` and `_nice_print` then may. The vector costs a step
per character; a UART's rate is the limit on a board anyway. The input
has no vector, as the console's input is the line and the keyboard both.

The counter routines read the low word first, as DEVICES.md §3 describes.
A program that shows a frame of the bitmap mode without tearing calls
`_nice_frame_wait`, and then `_nice_bitmap_copy` at once: the copy then
starts in the vertical blank, and stays ahead of the display (DEVICES.md
§1.12). `_nice_frame_wait` never returns on a system whose frame counter
is memory, such as the simulation of the FPGA core in `hdl/`, so a
program for it copies without waiting. A frame of the high-resolution
mode is shown in the same way, with `_nice_hires_copy`.
The screen routines write `0xFFFF0000` to
`0xFFFF09FF`, so with the emulator's `-2004` they miss the screen. On a
system without a screen, those words are RAM or nothing.

The C library below has the same routines, in `nice.h`.

### Screen colors

A word of the screen has the background color in bits 31..20 and the
foreground in bits 19..8 (DEVICES.md §1.1). The runtime names 15
colors, each as a foreground and as a background:

| Name | Red, green, blue |
|---|---|
| `BLACK` | `000` |
| `RED` | `F00` |
| `GREEN` | `0F0` |
| `YELLOW` | `FF0` |
| `BLUE` | `00F` |
| `MAGENTA` | `F0F` |
| `CYAN` | `0FF` |
| `WHITE` | `FFF` |
| `GRAY` | `888` |
| `LIGHT_GRAY` | `CCC` |
| `LIGHT_RED` | `F66` |
| `LIGHT_GREEN` | `8E8` |
| `LIGHT_BLUE` | `0DF` |
| `NAVY` | `00A` |
| `DARK_BLUE` | `036` |

The first eight are the full intensities, and the others the shades
that the demo and NiceMonMEGA65's displays use. A color is a foreground
and a background added or or-ed, and a color left out is black. The
names are `NICE_FG_YELLOW` and `NICE_BG_BLUE` in `colors.nasm` and
`nice.h`, `fg_yellow` and `bg_blue` in `nice.zig`, and `FG_YELLOW` and
`BG_BLUE` in `nice.rs`. In assembly, the demo writes its title bar as
`NICE_FG_WHITE + NICE_BG_NAVY`. `test/colors.py`, which `make test`
runs, checks that the four files give every name the same value.

Bit 9 of the mode word turns on the attributes of DEVICES.md §1.1 in
the text: the lowest bit of the foreground's blue underlines a
character, and that of the background's blue makes it blink. The four
files name them `NICE_ATTR_UNDERLINE` (`0x00000100`), `NICE_ATTR_BLINK`
(`0x00100000`), and both `NICE_ATTR_MASK`, as `attr_underline` in
`nice.zig` and `ATTR_UNDERLINE` in `nice.rs`, and the bit of the mode
word `NICE_MODE_ATTRS` (`0x200`) in `nice.h`, `mode_attrs` in
`nice.zig`, and `MODE_ATTRS` in `nice.rs`. The colors with a blue of
`F`, `BLUE`, `MAGENTA`, `CYAN`, `WHITE`, and `LIGHT_BLUE`, have the
bits set, so a program that turns the attributes on clears them where
it wants neither: `NICE_FG_WHITE & ~NICE_ATTR_MASK` is white, without
the underline. Assembly has no `&`, and takes out the one bit that the
color has: `NICE_FG_WHITE - NICE_ATTR_UNDERLINE`. The blank of the
screen, `NICE_SCREEN_BLANK`, is white on black without them,
`0x000FFE20`.

## Floating point

NICE has no float instructions. The float library, `float_fpu.nasm`,
does the float arithmetic with the FPU of DEVICES.md §11, so a program
that uses floats runs only on a system that has it. `___wasm_start`
checks for it, and traps with code 9 where it is missing (WASM.md,
Start-up). A system without the FPU still runs integer programs.

A routine pushes the operands, writes a command, reads the result, and
pops it, so it leaves the FPU's stack as it found it. A routine of the
table below uses at most two of its values (DEVICES.md §11.5). An entry
sets the command in R5 and jumps to a part that the entries share, so
the library is 298 words, as `make words` in `bench/` prints, 176 of
them for the float operations and the
rest for the functions of `math.h` (Math functions, below). A program
that calls any routine of it is joined with all of it. An
`f32` goes in and out through the view `FPU_X_S`, and `+`, `−`, `×`,
`÷`, and the square root set the command's S bit, which rounds the
result to binary32 on the stack: that is the correctly rounded `f32`
result. A `long long` to `f32` from 2⁵³ on is shifted right by 11 with a
sticky bit first, as through binary64 it would be rounded twice. Every
NaN it gives is the canonical one, `0x7FF80000_00000000` or
`0x7FC00000`, which wasm allows. The routines take and return the bits
of the numbers, an `f32` in one word and an `f64` in two, low word
first, by the rules of ABI.md. `test/float_fpu.py` checks them against
exact arithmetic (Test, below).

| Labels | Result |
|---|---|
| `___addsf3`, `___subsf3`, `___mulsf3`, `___divsf3` | f32 +, −, ×, and ÷, rounded to nearest. |
| `___adddf3`, `___subdf3`, `___muldf3`, `___divdf3` | The same for f64. |
| `___eqsf2`, `___nesf2`, `___ltsf2`, `___lesf2`, `___gtsf2`, `___gesf2` | Compare two f32: below 0, 0, or above 0, as libgcc does. For a NaN, the result makes the test fail, except for `ne`. |
| `___eqdf2` and the others with `df` | The same for f64. |
| `___floatsisf`, `___floatunsisf`, `___floatdisf`, `___floatundisf` | f32 from an `int`, `unsigned int`, `long long`, or `unsigned long long`. |
| `___floatsidf`, `___floatunsidf`, `___floatdidf`, `___floatundidf` | The same to f64. |
| `___fixsfsi`, `___fixunssfsi`, `___fixsfdi`, `___fixunssfdi` | f32 to those integers, toward 0. Out of range they saturate, and a NaN gives 0, as wasm's `trunc_sat` does. |
| `___fixdfsi`, `___fixunsdfsi`, `___fixdfdi`, `___fixunsdfdi` | The same from f64. |
| `___extendsfdf2`, `___truncdfsf2` | f32 to f64, and f64 to f32 rounded to nearest. |
| `___sqrtsf`, `___ceilsf`, `___floorsf`, `___truncsf`, `___nearestsf` | The square root, rounded to nearest, and rounding to an integral value: up, down, toward 0, and to nearest with ties to even. |
| `___minsf`, `___maxsf` | As wasm defines them: a NaN gives a NaN, and −0 is less than +0. |
| The same with `df` | For f64. |

The library also holds most functions of the C library's `math.h`, at
the labels `_name`, which the C library declares as imports from `env`
(Math functions, below): `_sin`, `_cos`, `_tan`, `_acos`, `_asin`,
`_atan`, `_atan2`, `_exp`, `_exp2`, `_fmod`, `_hypot`, `_ldexp`, `_log`,
`_log10`, `_log2`, `_pow`, `_round`, and `_scalbn`, and their float
versions with `f`, such as `_asinf`. Each pushes its operands and runs one
command of DEVICES.md §11.3, but `_pow` and `_hypot`, which first give
C's results where the FPU's NaN rule differs: `pow` of a zero exponent
or of 1 is 1, and `hypot` of an infinity is +∞, with a NaN as the other
operand too. A function of the FPU needs k values of the stack above
its operands, up to 15 in all for `POW`, so a caller keeps at most one
value on the FPU's stack across these (ABI.md). A program that defines
one of these labels itself, such as a Zig or Rust module that exports a
function `pow`, cannot be joined with the library. `nicebuild.py` joins
the library only for a label that the program uses and does not define,
so such a program builds as long as it uses no float.

## C library

`libc/` is a small C standard library for C code that reaches NICE
through wasm. It is written in C and compiled to wasm, to the archive
`libc/libc.a`, which `make -C runtime/libc` builds with clang. wasm-ld
links it into the program's module and, as it collects unused sections by
default, keeps only the functions the program uses. So it adds
nothing to the joined assembly files. The Zig recipe below does the same:
Zig keeps only the objects of `libc.a` that the program references.

| Header | Functions |
|---|---|
| `stdio.h` | `FILE`, `stdin`, `stdout`, `stderr`, `putchar`, `puts`, `getchar`, `fputc`, `putc`, `fputs`, `fgetc`, `getc`, `ungetc`, `fgets`, `fflush`, `printf`, `fprintf`, `sprintf`, `snprintf`, `vprintf`, `vfprintf`, `vsprintf`, `vsnprintf`, the same without the float conversions, with newlib's names: `iprintf`, `fiprintf`, `siprintf`, `sniprintf`, `viprintf`, `vfiprintf`, `vsiprintf`, `vsniprintf`, and `scanf`, `fscanf`, `sscanf`, `vscanf`, `vfscanf`, `vsscanf`, and the same without the float conversions: `iscanf`, `fiscanf`, `siscanf`, `viscanf`, `vfiscanf`, `vsiscanf` |
| `string.h` | `memcpy`, `memmove`, `memset`, `memcmp`, `memchr`, `strlen`, `strnlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat`, `strchr`, `strrchr`, `strstr`, `strcspn` |
| `stdlib.h` | `malloc`, `calloc`, `realloc`, `free`, `abs`, `labs`, `llabs`, `atoi`, `atol`, `strtol`, `strtoul`, `atof`, `strtod`, `strtof`, `rand`, `srand`, `abort`, `exit` |
| `math.h` | In double, and in float with an `f`, such as `sinf`: `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `atan2`, `exp`, `exp2`, `log`, `log10`, `log2`, `pow`, `hypot`, `sqrt`, `fmod`, `frexp`, `ldexp`, `scalbn`, `modf`, `floor`, `ceil`, `trunc`, `round`, `rint`, `nearbyint`, `fabs`, `copysign`, `fmin`, and `fmax`. The macros `fpclassify`, `isfinite`, `isinf`, `isnan`, `isnormal`, `signbit`, `HUGE_VAL`, `HUGE_VALF`, `INFINITY`, `NAN`, and `math_errhandling`, the types `float_t` and `double_t`, and POSIX's constants, such as `M_PI`. See Math functions below. |
| `assert.h` | `assert` and `static_assert`. A failed `assert` prints `file:line: function: Assertion `expr' failed.` and calls `abort`. `-DNDEBUG` removes the checks. |
| `time.h` | `clock`, with `CLOCKS_PER_SEC` 1000000 and `clock_t` unsigned, from the microsecond counter of DEVICES.md §3, which counts the host's time in the emulator, and wraps after 71.6 minutes on a board; `time`, from the clock of the time of day of DEVICES.md §10, which returns −1 while the clock holds no time; and the types `clock_t` and `time_t`. |
| `errno.h` | `errno`, one for the whole program, 0 at start, and the codes `EINVAL`, `EDOM`, `ERANGE`, `EILSEQ`, and `ENOSYS`. Only the conversions from text and `getentropy` set it: `strtol` and `strtoul`, and so `atoi` and `atol`, to `ERANGE` on an overflow and to `EINVAL` for a base other than 0 and 2 to 36, and `strtod` and `strtof`, and so `atof` and `scanf`, to `ERANGE` when a float overflows or underflows, and to `EINVAL` when there is none. |
| `unistd.h` | `getentropy`, which fills up to 256 bytes from the word of random numbers of DEVICES.md §15, and returns 0. It returns −1 and sets `errno` to `EINVAL` for more than 256 bytes, and to `ENOSYS` on a system without the generator, whose word reads 0. |
| `ctype.h` | `isalnum`, `isalpha`, `iscntrl`, `isdigit`, `isgraph`, `islower`, `isprint`, `ispunct`, `isspace`, `isupper`, `isxdigit`, `tolower`, `toupper` |
| `nice.h` | The device routines (see above): `nice_putc`, `nice_getc`, `nice_pollc`, `nice_print`, `nice_cycles`, `nice_instructions`, `nice_micros`, `nice_clock`, `nice_clock_isset`, `nice_clock_set`, and `nice_random`, the word of random numbers of DEVICES.md §15, or 0 on a system without it (C only, with no assembly routine), `nice_screen_put`, `nice_screen_clear`, `nice_frame_wait`, `nice_bitmap_copy`, which takes the address of a C array of the pixels' bytes, a multiple of 4, `nice_palette_default`, `nice_hires_copy`, which takes a frame as `nice_bitmap_copy` does, `nice_palette_hires`, the sprites' `nice_sprites_on`, `nice_sprite_move`, `nice_sprite_show`, `nice_sprite_hide`, `nice_sprite_bitmap`, and `nice_sprite_palette`, whose arrays are of `unsigned`, and the keys' `nice_keys_present` and `nice_key_down`, with `NICE_SCREEN_COLS`, `NICE_SCREEN_ROWS`, and `NICE_SCREEN_BLANK`, the blank it writes, and the names of the colors, `NICE_FG_*` and `NICE_BG_*`, and of the attributes, `NICE_ATTR_*` (Screen colors, above). Also `nice_peek`, `nice_poke`, `nice_heap_end`, `nice_grow`, and `nice_base`, the `nice` imports of WASM.md, and the devices' addresses, for devices that have no routine, among them `NICE_SCREEN_MODE`, the screen's mode word, with `NICE_MODE_TEXT`, `NICE_MODE_CHUNKY`, `NICE_PIXEL_COLS`, and `NICE_PIXEL_ROWS` (DEVICES.md §1.10), `NICE_MODE_BITMAP`, `NICE_BITMAP_COLS`, `NICE_BITMAP_ROWS`, `NICE_BITMAP_WORDS`, and `NICE_PALETTE` (§1.12), `NICE_MODE_HIRES`, `NICE_HIRES_COLS`, `NICE_HIRES_ROWS`, and `NICE_HIRES_WORDS` (§1.13), `NICE_FRAMES`, the frame counter (§1.11), `NICE_MODE_ATTRS`, the attributes of §1.1, and for the sprites of §13 `NICE_MODE_SPRITES`, `NICE_SPRITES`, `NICE_SPRITE_PALETTES`, `NICE_SPRITE_BITMAPS`, `NICE_SPRITE_SHOW`, the bits `NICE_SPRITE_MIRROR_X`, `NICE_SPRITE_MIRROR_Y`, `NICE_SPRITE_MAGNIFY_X`, `NICE_SPRITE_MAGNIFY_Y`, `NICE_SPRITE_BEHIND`, and `NICE_SPRITE_8BIT`, `NICE_SPRITE_COUNT`, `NICE_SPRITE_SIZE`, `NICE_SPRITE_BITMAP_WORDS`, `NICE_SPRITE_COLS`, and `NICE_SPRITE_ROWS`, and for the keys held down of §14 `NICE_KEYS`, `NICE_KEYS_SIGNATURE`, `NICE_KEYS_ID`, and the IDs `NICE_KEY_A` (the letters follow it), `NICE_KEY_1` (the digits 1 to 9 follow it), `NICE_KEY_0`, `NICE_KEY_RETURN`, `NICE_KEY_ESC`, `NICE_KEY_SPACE`, `NICE_KEY_RIGHT`, `NICE_KEY_LEFT`, `NICE_KEY_DOWN`, `NICE_KEY_UP`, `NICE_KEY_LCTRL`, `NICE_KEY_LSHIFT`, and `NICE_KEY_RSHIFT`. The sound, the SD card, and the network have no names there: a program uses their addresses of DEVICES.md with `nice_peek` and `nice_poke`, such as `nice_poke(0xFFFFFF08, w)` for a write of `OPM_WRITE`. |

The device routines, in `src/nice.c`, are the only functions that touch
hardware. They use `nice_peek` and `nice_poke`. `nice_putc` is not among
them: `nice.h` declares it as an import from `env`, as `stdlib.h` declares
`exit`, so it is `_nice_putc` of `lib.nasm` (WASM.md), and every byte of
the library's output goes through `___putc_vector`, at the cost of a call
per byte. `nice_print` writes the
bytes of a C string in linear memory, where `_nice_print` in `lib.nasm`
writes one character per word. `fputc`, `fputs`, and `puts` write with `nice_putc` and
`nice_print`, and `fgetc` reads with `nice_getc` (DEVICES.md §1).
`stdin` is a text stream, whose line ends C lets the library translate:
`fgetc`, and so `getchar`, `fgets`, and `scanf`, return a CR, which the
Enter key sends (DEVICES.md §1), as `'\n'`, and a CR LF as one `'\n'`.
After a CR it does not wait for an LF, which a keyboard never sends: the
next read drops one. `nice_getc` returns the bytes as they come.
`getchar` waits until a byte is there. It
returns `EOF` once the line's input has ended, that of the emulator's
stdin or of the debug link's host; a keyboard's bytes may still come
after that (DEVICES.md §1). The emulator reads the input from stdin, or from the file
that `--input` names. Clang's own `stddef.h`,
`stdint.h`, `stdarg.h`, `stdbool.h`, and `limits.h` complete the headers.

The library is small on purpose:

- The only streams are `stdin`, `stdout`, and `stderr`, all on the
  console. `stdout` and `stderr` are two `FILE` objects that write to the
  same console, and the output functions ignore which stream they get.
  `ungetc` holds one byte per stream. These functions are missing:
  - in `stdio.h`, `fopen`, `fclose`, `fread`, `fwrite`, `fseek`, `feof`,
    `ferror`, `perror`, `setvbuf`, `rewind`, and `clearerr`;
  - in `stdlib.h`, `strtoll`, `strtoull`, `strtold`, `atoll`, `qsort`, `bsearch`, `div`, `ldiv`, `getenv`, and `system`;
  - in `string.h`, `strcoll`, `strspn`, `strpbrk`, `strtok`, `strdup`, and
    `strerror`;
  - in `ctype.h`, `isblank`;
  - in `time.h`, `difftime`, `mktime`, and `strftime`;
  - in `math.h`, the hyperbolic functions, `cbrt`, `expm1`, `log1p`, `fma`, `remainder`, `lround` and the other
    conversions to integers, `nextafter`, the comparison macros such as
    `isgreater`, and every `long double` function.
- `scanf` and `sscanf` support white space and ordinary characters in the
  format, `*` to read without storing, a width, the length modifiers
  `hh h l ll z t j`, and the conversions `d i u o x X p c s [ n %`, and
  `e E f F g G a A`, which read a float as `strtod` does, into a `float`,
  or into a `double` with `l`. A set in `[` may hold ranges such as
  `a-z`, and `^` first negates it. `scanf` gives back the one byte it read
  too far, for the next `getchar` or `scanf`, with `ungetc`. A float cut
  off, such as `1e+` before a letter, is a matching failure, as C says,
  and stays read.
- `strtod`, `strtof`, `atof`, and the float conversions of `scanf` are
  musl's `floatscan`, in `src/floatscan.c`, in `double` where musl has
  `long double`, under musl's license. They read decimal and hex floats,
  infinities, and NaNs, and round correctly, ties to even, subnormals
  included. In `double`, as musl builds it where `long double` is
  `double`, musl's code has five faults, which the file lists and fixes: three
  roundings of hex floats and of the smallest subnormals, a lost sign, and
  a missing `ERANGE`. `fuzz_strtod.py` (below) checks the result against
  exact arithmetic. The float arithmetic is the float library's, so a
  program that calls `scanf`, even only for integers, is joined with
  the float library. `sscanf` with `%d` alone is 5740 words, and the float
  library comes with it, 298 words more. This size, and those of
  `siscanf`, `printf`, and `iprintf` below, are those of the programs of
  `bench/libc/`, built with `nicebuild.py` and counted by `words.py`
  with no runtime, as `make words` in `bench/` prints them.
- The i family, `iscanf` and its relatives, with newlib's names, is
  `scanf` without the float conversions: `siscanf` with `%d` alone is
  2842 words, and is joined without the float library. A float
  conversion, `%*f` too, is a matching failure, as a conversion that
  `scanf` does not know is: it reads no input, ends the scan, and the
  call returns the number of values stored so far. The two families share
  one scanner, which reads a float through a pointer that only `scanf` and
  its relatives pass, so a program that calls both gets the scanner once.
  `make test` checks that `test/iscanf.c` and `test/iprintf.c` name no
  label of the float library.
- `printf` supports the flags `- + space # 0`, with `+` and space for the
  signed and float conversions, as C defines them, a width and a
  precision (either may be `*`), the length modifiers `hh h l ll z t j`,
  and the conversions `d i u o x X c s p %`, and `e E f F g G a A` for a
  `double`. Any other conversion, such as `%Lf` for a `long double`, is
  printed as it stands. `%p` prints `0x` and the address in hex, `0x0` for
  a null pointer.
- The float conversions of `printf` are musl's `fmt_fp`, taken apart from
  the bits of the `double` and rounded with integers, so that `printf`
  needs no float library. They print the exact decimal value, rounded to
  nearest, ties to even, as glibc does. `%a` prints a 1 before the point,
  also for a subnormal, as musl does, or a 2 when the rounding carries
  into it, such as `0x2p+0` for `%.0a` of 1.5. They cost every program
  that calls `printf` 2108 words: `printf` with `%d` alone is 4989 words.
  `%f` of 1e300 takes about 48000 steps.
- The i family, `iprintf` and its relatives, with newlib's names, is
  `printf` without the float conversions, for a program that must be
  small: `iprintf` with `%d` alone is 2881 words. It prints `e E f F g G
  a A` as they stand, as `printf` prints a conversion that it does not
  know, and takes their `double` from the arguments, so that those after
  them stay in place. The two families share one formatter, which calls
  the float conversions through a pointer that only `printf` and its
  relatives pass, so a program that calls both gets the formatter once.
- `strtol` and `strtoul` saturate on overflow and set `errno` to `ERANGE`. A base other than 0 and 2 to 36 converts nothing, as no digits, and sets `errno` to `EINVAL`. `strtod` and `strtof`, and so `atof` and `scanf`, set it for a float, as the `errno.h` row above says. `getentropy` sets it as the `unistd.h` row above says. No other function sets `errno`: the math functions report no error (Math functions below), `malloc` returns `NULL` with no code, and `scanf` keeps the low bits of a number too large for its type, as C leaves it undefined.
- `exit` is the assembly routine `_exit` of the start-up code: with `start_wasm.nasm`, the `HALT` after `main`, with the status in R1, so the emulator exits with status 0, under a monitor a return to it, and in routines for a host a `HALT` too (ABI.md). `EXIT_SUCCESS` is 0 and `EXIT_FAILURE` 1. There is no `atexit`. `abort` and a failed `assert` trap (WASM.md), so the emulator exits with status 2.
- `rand` is the linear congruential generator of the C standard's example, `srand(1)` at start, as ISO C wants of a program that calls no `srand`. It does not seed itself from the word of random numbers: a program that wants other numbers on each run calls `srand(nice_random())`.
- `malloc` is first fit, with an 8-byte header on each block, and merges
  neighboring free blocks. `realloc` to a smaller size, 0 included,
  keeps the block. The heap starts at wasm-ld's `__heap_base`
  and ends at `nice_heap_end()`. It grows with `nice_grow`, which is
  `memory.grow`, so only up to nicewasm's `--memory-pages`. Where only
  the start of the memory is reserved, with nicewasm's `--memory-bytes`
  or `--ram`, the heap ends there, and cannot grow (WASM.md, The module
  `nice`).

Compile with the library's headers and link with `libc.a`, for example:

    make -C runtime/libc
    clang --target=wasm32 -mbulk-memory -O2 -ffreestanding -nostdlibinc \
        -isystem runtime/libc/include -nostdlib -Wl,--no-entry -Wl,--export=main \
        -Wl,--stack-first -Wl,-z,stack-size=4096 -Wl,--initial-memory=65536 \
        -o prog.wasm prog.c runtime/libc/libc.a

Then translate, join, and assemble as for any wasm module
([translator README](../translator/README.md)). `-ffreestanding` keeps
clang from treating the library's functions as built-ins, for example from
turning `printf("x\n")` into `puts("x")`. `-mbulk-memory` matters
here too: the library's `memcpy`, `memmove`, and `memset` are
`memory.copy` and `memory.fill`. `--stack-first` makes an overflow of the
program's stack in linear memory trap instead of overwriting the data
(translator README); each `printf` call takes some of that stack for its
arguments.

**From Zig and Rust.** The library is plain wasm code with C names, so
Zig and Rust code can call it too, but this is not the preferred way. It
ties a Zig or Rust program to a C library and to clang, and `printf`
loses the type checks of the languages' own formatting. To try it, declare
the functions and link `libc.a`:

    // Zig
    extern fn printf(fmt: [*:0]const u8, ...) c_int;
    zig build-exe ... prog.zig runtime/libc/libc.a

    // Rust
    extern "C" { fn printf(fmt: *const u8, ...) -> i32; }
    rustc ... -C link-arg=runtime/libc/libc.a prog.rs

The preferred way is `nice.zig` or `nice.rs`, below.

### Math functions

Most functions of `math.h` are routines of the float library (Floating
point, above), on the functions of the FPU (DEVICES.md §11.3): `sin`,
`cos`, `tan`, `acos`, `asin`, `atan`, `atan2`, `exp`, `exp2`, `fmod`,
`hypot`, `ldexp`, `log`, `log10`, `log2`, `pow`, `round`, and `scalbn`,
and their float versions.
`math.h` declares each as an import from `env`, so a call is a call of
its label, `_pow` for `pow`, and a program that calls one is joined with
the float library, as `nicebuild.py` does. A float version pushes its
operands through `FPU_X_S`, runs the binary64 command, and reads the
result through `FPU_X_S`, which rounds it once to binary32.

The others are C, in `libc/src/math/`:

- `frexp`, `modf`, `fmin`, and `fmax` and their float versions are
  musl's, from musl 1.2.5, unchanged, under musl's MIT license, which
  `libc/src/math/COPYRIGHT` holds.
- `libm.h` stands in for musl's internal header, and `builtin.c` holds
  the functions that `math.h` maps to clang's built-ins.

These hold for the functions, those of the FPU and those in C:

- **Accuracy.** Each result is within 1 ulp of the true value, but
  those of `hypot`, within 1.1, and of `atan2`, within 1.6. Both follow
  musl's code, as the FPU's functions do, and round before their last
  step. `hypot` rounds the sum of the squares, and its error reaches
  1.03 ulp where both arguments are just above the same power of two.
  `atan2` rounds y / x before its `atan`, and its error reaches 1.52
  ulp where the quotient is just above a power of two and the result
  just below it (DEVICES.md §11.3). A float function rounds a binary64
  result once, so its error is at most some 0.5 ulp, and `acosf(-1)`
  and `atanf(∞)` are the floats nearest π and π/2. `sqrt`, `fmod`,
  `frexp`, `ldexp`, `scalbn`, `modf`, `fmin`, `fmax`, the roundings,
  `fabs`, and `copysign` are exact.
- **The bits.** `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `atan2`,
  `log10`, and `hypot` follow musl's code, so their results are musl's,
  bit for bit, on a host with IEEE 754 doubles and no fused
  multiply-add, but for a few results of `sin`, `cos`, and `tan` from
  2²⁰·π/2 on, which are 1 ulp apart (DEVICES.md §11.3). `log`, `log2`, `exp`, `exp2`, and `pow` follow fdlibm's
  and FreeBSD's code, where musl has newer code with other results:
  `exp(1)` is the double above e, 0.67 ulp off, where musl gives the
  nearest.
- **No error reports.** No function sets `errno`, and the C library reads
  no flag of the FPU, so `math_errhandling` is 0. A domain error gives a
  NaN, a pole or an overflow an infinity, and an underflow 0 or a
  subnormal. C17 7.12 asks for `MATH_ERRNO` or `MATH_ERREXCEPT`, so this
  departs from it. Clang assumes the same for wasm32: unless told
  otherwise, it takes math functions to leave `errno` alone.
- **The special values** are C's. Where the FPU gives a NaN for a NaN
  operand and C does not, `pow` and `hypot` give C's result: `pow(1, y)`
  and `pow(x, ±0)` are 1, and `hypot` of an infinity is +∞, with a NaN
  as the other operand too.
- **Round to nearest only.** The FPU has no other rounding mode, and
  there is no `fenv.h`, so `nearbyint` is `rint`.
- **Built-ins.** `math.h` defines `sqrt`, `fabs`, `copysign`, `floor`,
  `ceil`, `trunc`, `rint`, `nearbyint`, and their float versions as
  macros for clang's built-ins. Each is one wasm instruction: a call of
  the float library, or a bit operation for `fabs` and `copysign`. The
  functions exist too, for a pointer to one. The classification macros
  test the bits, with no call.
- **No `long double`.** wasm32's `long double` is a binary128, which the
  float library does not support.

A call costs, on the emulator with the math unit, the steps below,
averaged over 32 arguments in the range each function is most used in,
such as −10 to 10 for `sin`, and with the few steps of the loop around
the call, which reads each argument from a `volatile` array of the
function's own type and stores the result, less the steps of two reads
of `nice_instructions` with nothing between them, which come before and
after the loop. `make mathsteps` in `bench/` prints them, from
`bench/libc/mathsteps.c`. A float
function passes one word for each operand, so it takes fewer steps than
the double one. `fmin` and `fmax` look at the signs first: for two
arguments of one sign they take 74 and 72 steps, and 51 and 50 in float,
and for two of different signs 57, and 36 in float. The table has half
of each. A write of a function's command to `FPU_CMD` is one step, and
the processor then waits for the FPU: on the FPGA, up to the cycles of
hdl/README.md (The floating-point unit), such as 1716 for `POW` and
3694 for `TAN` of a huge argument. The emulator counts no such wait. Each function in C also
brings the words below into the program: its own and those of the
routines it calls, the float library not counted, which has the others.
`make words` in `bench/` prints them: the words of a module of
`bench/libc/mathbase.c`, a function that uses the float library, with
the function exported too, less those of that module alone. A program
that uses all of them gets 800 words, as `make words` prints too.
`frexp` and `modf` are 156 and 194 words, and their float versions 146
and 132. The words of a function include the padding before its entry
(ABI.md), 1 word or none.

| Function | Steps, double | Steps, float | Words, double | Words, float |
|---|---|---|---|---|
| `tan`, `asin`, `acos`, `atan`, `exp`, `log`, `log10`, `log2` | 20 | 17 | 0 | 0 |
| `sin`, `cos`, `exp2` | 19 | 16 | 0 | 0 |
| `atan2`, `fmod` | 32 | 25 | 0 | 0 |
| `pow` | 37 | 28 | 0 | 0 |
| `hypot` | 40 | 31 | 0 | 0 |
| `sqrt`, `floor` | 19 | 16 | 2 | 2 |
| `round` | 19 | 17 | 0 | 0 |
| `fmin`, `fmax` | 66, 65 | 44, 43 | 62, 60 | 38, 38 |
| `fabs` | 10 | 8 | 4 | 4 |

`libc/test/math.c` checks each function and macro on the cases whose
results C17 Annex F gives, on exact results, on a few known values, on
huge arguments of `sin`, `cos`, and `tan`, and on two routines of the
float library called through a pointer, 286 checks in all.
`libc/test/fuzz_math.py` (Test, below) checks them on random arguments.

## Zig and Rust

`nice.zig` and `nice.rs` give Zig and Rust code the device routines that
`nice.h` gives C code, with names and types that suit each language, and
console output through the language's own formatting. They declare the
routines as imports from `env`, which the translator calls at their labels
(WASM.md), so the calls go to the assembly routines in `lib.nasm`.
`nice_print` is left out, since it takes one character per word; `write`
prints a byte slice instead.

| | Zig, `nice.zig` | Rust, `nice.rs` |
|---|---|---|
| The `nice` imports | `peek`, `poke`, `base` | `peek`, `poke`, `base`, safe wrappers |
| Output | `putc(c)`, `write(bytes)`, `print(fmt, args)` with `std.fmt`, and `writer`, a `std.Io.Writer` | `putc(c)`, `write(bytes)`, `print!` and `println!` with `core::fmt`, and `Console`, a `core::fmt::Write` |
| Input | `getc()`, a `?u8`, `pollc()`, a `Poll`: `.byte`, `.empty`, or `.end`, and `readLine(buf)`, a `?[]u8` | `getc()`, an `Option<u8>`, `pollc()`, a `Poll`: `Byte`, `Empty`, or `End`, and `read_line(buf)`, an `Option<&str>` |
| Counters | `cycles()`, `instructions()` | `cycles()`, `instructions()` |
| Random numbers | for DEVICES.md §15, `random()`, a `u32`, 0 on a system without the generator, and `random_word`, its address | `random()`, a `u32`, and `RANDOM` |
| Screen | `screenPut(col, row, c)`, `screenClear()`, `screen_cols`, `screen_rows`, `screen_blank`, the colors `fg_*` and `bg_*`, the attributes `attr_*` and `mode_attrs` of DEVICES.md §1.1, and for the chunky mode of DEVICES.md §1.10 `screen_mode`, the address of the mode word, `mode_text`, `mode_chunky`, `pixel_cols`, and `pixel_rows` | `screen_put(col, row, c)`, `screen_clear()`, `SCREEN_COLS`, `SCREEN_ROWS`, `SCREEN_BLANK`, the colors `FG_*` and `BG_*`, the attributes `ATTR_*` and `MODE_ATTRS`, and for the chunky mode `SCREEN_MODE`, `MODE_TEXT`, `MODE_CHUNKY`, `PIXEL_COLS`, and `PIXEL_ROWS` |
| Bitmap mode and frames | for DEVICES.md §1.11 and §1.12, `frameWait()`, `bitmapCopy(frame)`, with a `*const [bitmap_words]u32`, `paletteDefault()`, `mode_bitmap`, `bitmap_cols`, `bitmap_rows`, `bitmap_words`, `palette`, and `frames`, the addresses of the palette and of the frame counter | `frame_wait()`, `bitmap_copy(frame)`, with a `&[u32; BITMAP_WORDS]`, `palette_default()`, `MODE_BITMAP`, `BITMAP_COLS`, `BITMAP_ROWS`, `BITMAP_WORDS`, `PALETTE`, and `FRAMES` |
| High-resolution mode | for DEVICES.md §1.13, `hiresCopy(frame)`, with a `*const [hires_words]u32`, `paletteHires()`, `rowPalettesCopy(palettes)`, with a `*const [hires_rows]u32`, `mode_hires`, `hires_cols`, `hires_rows`, `hires_words`, `mode_row_palettes`, and `row_palettes`, the address of the table | `hires_copy(frame)`, with a `&[u32; HIRES_WORDS]`, `palette_hires()`, `row_palettes_copy(palettes)`, with a `&[u32; HIRES_ROWS]`, `MODE_HIRES`, `HIRES_COLS`, `HIRES_ROWS`, `HIRES_WORDS`, `MODE_ROW_PALETTES`, and `ROW_PALETTES` |
| Sprites | for DEVICES.md §13, `spritesOn(mode)`, a `bool`, `spriteMove(n, x, y)`, `spriteShow(n, b)`, `spriteHide(n)`, `spriteBitmap(b, bitmap)`, with a `*const [sprite_bitmap_words]u32`, `spritePalette(n, colors)`, with a `*const [16]u32`, and `mode_sprites`, `sprites`, `sprite_palettes`, `sprite_bitmaps`, `sprite_show`, `sprite_mirror_x`, `sprite_mirror_y`, `sprite_magnify_x`, `sprite_magnify_y`, `sprite_behind`, `sprite_8bit`, `sprite_width`, `sprite_height`, `sprite_count`, `sprite_size`, `sprite_bitmap_words`, `sprite_cols`, `sprite_rows`, and `sprite_row_cols` | `sprites_on(mode)`, a `bool`, `sprite_move(n, x, y)`, `sprite_show(n, b)`, `sprite_hide(n)`, `sprite_bitmap(b, bitmap)`, with a `&[u32; SPRITE_BITMAP_WORDS]`, `sprite_palette(n, colors)`, with a `&[u32; 16]`, and `MODE_SPRITES`, `SPRITES`, `SPRITE_PALETTES`, `SPRITE_BITMAPS`, `SPRITE_SHOW`, `SPRITE_MIRROR_X`, `SPRITE_MIRROR_Y`, `SPRITE_MAGNIFY_X`, `SPRITE_MAGNIFY_Y`, `SPRITE_BEHIND`, `SPRITE_8BIT`, `SPRITE_WIDTH`, `SPRITE_HEIGHT`, `SPRITE_COUNT`, `SPRITE_SIZE`, `SPRITE_BITMAP_WORDS`, `SPRITE_COLS`, `SPRITE_ROWS`, and `SPRITE_ROW_COLS` |
| Keys held down | for DEVICES.md §14, `keysPresent()` and `keyDown(id)`, each a `bool`, with a `u8` ID, `keys`, `keys_signature`, `keys_id`, and the IDs `key_a`, `key_1`, `key_0`, `key_return`, `key_esc`, `key_space`, `key_right`, `key_left`, `key_down`, `key_up`, `key_lctrl`, `key_lshift`, and `key_rshift`, as in `nice.h` | `keys_present()` and `key_down(id)`, each a `bool`, with a `u8` ID, `KEYS`, `KEYS_SIGNATURE`, `KEYS_ID`, and the IDs `KEY_A` to `KEY_RSHIFT`, as in Zig |
| Joysticks | for DEVICES.md §14, `joysPresent()`, a `bool`, `joy(n)`, a `u32`, and `joys`, `joys_signature`, `joys_id`, `joy_up`, `joy_down`, `joy_left`, `joy_right`, and `joy_fire` | `joys_present()`, a `bool`, `joy(n)`, a `u32`, and `JOYS`, `JOYS_SIGNATURE`, `JOYS_ID`, `JOY_UP`, `JOY_DOWN`, `JOY_LEFT`, `JOY_RIGHT`, and `JOY_FIRE` |
| Heap | `heap`, a `std.mem.Allocator` | `Heap`, a `GlobalAlloc` for the `alloc` crate |
| Math | none needed: `@sqrt`, `@sin`, and `std.math` | `Float`, std's math methods for `f64` and `f32` |

`getc` waits until a byte is there, and returns null or `None` once the
line's input has ended, as `nice_getc` returns −1.

`readLine` and `read_line` read a line into a buffer and return it,
without its end: `\n`, `\r`, which the Enter key sends (DEVICES.md §1),
or `\r\n`. After a `\r` they do not wait for a `\n`, which a keyboard
never sends: the next call drops one. `getc` and `pollc` return the
bytes as they come. A line longer than
the buffer is cut off: the bytes that fit are returned, and the rest of
the line is read and dropped. A last line with no end before the end of
the input is returned too, and after it null or `None`. In Rust, bytes
that are not UTF-8, such as a character cut in two by the buffer's end,
end the string at the last whole character. There is no `scanf`; a
program parses the line with the language's own functions:

    // Zig
    var it = std.mem.tokenizeAny(u8, line, " ");
    while (it.next()) |w| sum += try std.fmt.parseInt(i32, w, 10);

    // Rust
    let sum: i32 = line.split_whitespace().filter_map(|w| w.parse::<i32>().ok()).sum();

`test/zigline.zig` and `test/rustline.rs` are examples.

**Floats.** Both languages compile `f32` and `f64` arithmetic into wasm
float instructions, which nicewasm turns into calls of the float
library, as for C, so a program that uses floats is joined with
the float library (Joining a program). Both print floats with their own
formatting code, `std.fmt` and `core::fmt`, which is part of the program,
so `{d}`, `{e}`, `{}`, and `{:e}` work.
The math functions come with the compiler, ported from musl, and are
compiled into the program as well:

- Zig's math builtins, such as `@sqrt`, `@sin`, `@exp`, and `@log`, and
  `std.math`, such as `std.math.pow` and `std.math.atan2`, need nothing
  from `nice.zig`. Zig's compiler_rt, which Zig puts in the module, does
  `f128` too.
- In a `#![no_std]` Rust program, `f64` and `f32` lack std's math
  methods, such as `sqrt`, `sin`, and `ln`. The trait `nice::Float`
  supplies them, with std's names: `abs`, `floor`, `ceil`, `trunc`,
  `round`, `round_ties_even`, `sqrt`, `cbrt`, `sin`, `cos`, `tan`, `asin`,
  `acos`, `atan`, `sinh`, `cosh`, `tanh`, `exp`, `exp2`, `ln`, `log10`,
  `log2`, `atan2`, `powf`, `hypot`, and `copysign`. Each calls the C
  function of compiler_builtins, which rustc links into the module:
  `use nice::Float;` and then `x.sqrt()`. `sqrt`, `abs`, the roundings
  but `round`, and `copysign` are wasm instructions there.

Both compilers' `exp` is the older fdlibm one, whose `exp(1)` is the
double above e, 0.67 ulp off, as the C library's is.
`test/zigfloat.zig` and `test/rustfloat.rs` print the results of each
kind of operation.

For Zig, add the file as the module `nice`, and import it with
`const nice = @import("nice");`:

    zig build-exe -target wasm32-freestanding -fno-entry -rdynamic -O ReleaseSmall \
        -fstrip --stack 4096 --initial-memory=65536 \
        --dep nice -Mroot=prog.zig -Mnice=runtime/nice.zig

For Rust, mount the file at the crate root as the module `nice`, so that
`print!` and `println!` find it, in a `#![no_std]` program:

    #[path = "runtime/nice.rs"]
    mod nice;

and compile as the [translator README](../translator/README.md) shows.
`test/nicezig.zig` and `test/nicers.rs` are examples.

### The heap

Zig code passes `nice.heap` where the standard library asks for an
`Allocator`, as in `list.append(nice.heap, x)`. Rust code names
`nice::Heap` as the allocator, for `Vec`, `String`, `Box`, and the rest
of the `alloc` crate:

    extern crate alloc;

    #[global_allocator]
    static HEAP: nice::Heap = nice::Heap;

Both work as the C library's `malloc`, above: first fit, with an 8-byte
header on each block, and neighboring free blocks merged. A smaller
size, or a larger one that still fits the block, keeps the block, as
Zig's `resize` and Rust's `realloc` ask. Blocks are 8-aligned; a larger
alignment costs that many bytes more. The heap starts at the linker's
`__heap_base`, using the rest of the initial memory first, and grows
with `nice.grow`, which is `memory.grow`, by the pages a block needs, so
a heap larger than the initial memory needs `--memory-pages` (translator
README). Where only the start of the memory is reserved, the heap ends
there. When the memory cannot grow, an allocation fails: Zig returns
`error.OutOfMemory`, and Rust's `alloc` crate panics, except in calls
such as `Vec::try_reserve`, which return an error. `test/zigheap.zig` and `test/rustheap.rs` are
examples.

Zig's own `std.heap.wasm_allocator`, which `std.heap.page_allocator` is
on wasm, also works, but costs much more memory. It leaves the free part
of the initial memory unused, and takes a whole page, 16384 words, for
each size class of small blocks. An `ArrayList` of 1000 `u32` needs
`--memory-pages 8` with it, 131072 words. `std.heap.FixedBufferAllocator`
over a static buffer needs no `memory.grow`, but frees only the last
block.

## Test

    make test

This builds the emulator, then joins each `test/X.nasm` with a start-up file,
`lib.nasm`, and `muldiv_mpu.nasm`. It assembles and runs the result and
compares the output and exit status with `test/X.expected`. The tests of
the muldiv routines run a second time with `muldiv_soft.nasm`, and compare
with `test/X_soft.expected`. `test/device.nasm` reads `test/device.input`
as its console input. The tests of the `_mon` start-up files, and
`test/exit_mon.nasm`, are joined after `test/monitor.nasm`, a stand-in for
a monitor at address 0, which calls the program at `0x40000` with a putc
routine of its own, `argc` = 1, and an `argv`, and halts when the program
returns, with the number of bytes its routine wrote in R2. `test/exit.nasm`
and `test/exit_mon.nasm` call `exit` from inside a nested call.
`test/console_mon.nasm` runs after `test/monitor_console.nasm`, the
stand-in with R1 = 0, so its output stays on the console.
`test/bitmap.nasm` runs with `--step-time`, so that its wait for the
frame counter takes the same steps each time. The expected
values were checked by hand. The comments in each test show how. They
count a word for each constant, so the tests are assembled with niceasm's
`--long`. Then `test/quickrun.py` runs each program once more with the
quick instructions (ISA.md §5.4), as a program of yours has them, and
compares with the same file, in which only the addresses may differ.

With `make test KEEP=DIR`, where DIR is an absolute path, each test also
leaves its program, the one with the quick instructions, in `DIR/X.bin`, and its console input, if any, in
`DIR/X.input`. The C library's tests leave `DIR/libc_X.bin`. `make
programs` in `hdl/` uses them to run the same programs on the FPGA core.
That compares the core with the emulator only, so a kept program that
is translated from wasm may reserve less of its memory than the test:
unless the test has nicewasm options of its own, it is translated again
with `--memory-bytes 8192`, then 16384, then 32768, and the first whose
output is the expected one is kept. `___wasm_start` then clears fewer
words. `mchess`, whose stack alone is 128 KB, keeps its four pages.
`test/bitmap.nasm` and `libc/test/frames.c` are not kept, as they wait
for the frame counter, which is memory on the core, and would never end.

Then it runs the C library's tests, `libc/test/X.c`, with
`libc/test/X.input` as the console input if there is one. Their `.wasm` files
are checked in, so no C compiler is needed; `make -C libc wasm` rebuilds
them and `libc.a`. Each is translated, joined with `start_wasm.nasm`,
`lib.nasm`, and `muldiv_mpu.nasm`, and the float library if it calls it,
and run. Its console output, `main`'s result in R1, and the
exit status are compared with `libc/test/X.expected`, which was written
by hand from the source. `exit.c` also runs as `libc/exit_mon`, joined
after `test/monitor.nasm` with `start_wasm_mon.nasm`, and its
`exit_mon.expected` shows R2 too, the bytes that went through the
stand-in's putc routine. `malloc.c` also runs as `libc/malloc_small`,
translated with `--memory-bytes 32768`, so that its heap ends in the
middle of the page, and fewer blocks fit before `malloc` fails. Its
output is the same. `noheap.c` also runs as `libc/noheap_cut`,
translated with `--memory-bytes 4108`, which ends the memory after
`malloc`'s own three words, 4 bytes below `__heap_base`: the heap is
empty, and `malloc` must return `NULL`. `nice.c` takes a frame of the
bitmap mode, 80 KB, and then one of the high-resolution mode, 160 KB,
from the heap, and is translated with `--memory-pages 4`, so that the
heap can grow to hold them. `random.c`
runs with `--step-time`, and again as `libc/random_none` with
`--no-cycle-counter` too, where the word of random numbers is memory and
reads 0, as on a system without the generator. `frames.c`
waits for two frames on the host's time, so it checks the order of the
counts and not their values, as a busy host passes more than one frame
in a wait. The exception is `mchess.expected`, 142 lines of
board output. It was checked against a native build of `mchess.c` on the
same input, and the perft counts 20, 400, and 8902 are the known ones for
the start position. The test runs perft only, so the search of `mchess`,
which needs the 128 KB stack, is not exercised. The core's runs (`make test KEEP=DIR`, for `hdl/`) leave `mchess.core.input` instead of
`mchess.input`: the same without `perft 3`, which takes some 10 million steps, and in
GHDL hours.

Then it runs the tests of `nice.zig` and `nice.rs`, `test/nicezig.zig`,
`test/zigpoll.zig`, `test/zigheap.zig`, `test/zignoheap.zig`, `test/zigline.zig`,
`test/zigfloat.zig`, `test/nicers.rs`, `test/rustpoll.rs`,
`test/rustheap.rs`, `test/rustnoheap.rs`, `test/rustline.rs`, and `test/rustfloat.rs`, the same
way, with `test/X.input`, if there is one, as the console input and
`test/X.expected`, written by hand from the source. `zigfloat` and
`rustfloat` are joined with the float library, and their expected values were checked with Python's `math` and `fractions`
modules. `test/zigheap.zig` and `test/rustheap.rs` are
translated with `--memory-pages 2`, so that their heap can grow by one
page, and no more. `test/zignoheap.zig` and `test/rustnoheap.rs` are
translated with `--memory-bytes`, so that the memory ends after their
static data, below `__heap_base`: the heap is empty, and an allocation
must fail. `test/nicezig.zig` and `test/nicers.rs` take a frame of the
bitmap mode and one of the high-resolution mode from the heap, and are
translated with `--memory-pages 4`.
Their `.wasm`
files are checked in; `make wasm` rebuilds them, with Zig 0.17 and rustc
with the `wasm32-unknown-unknown` target.

`test/colors.py` checks that `colors.nasm`, `nice.h`, `nice.zig`, and
`nice.rs` give each color of Screen colors and each attribute the same
value, that the blank is `0x000FFE20` in `lib.nasm` and the last three,
that `devices.nasm` and the last three give the screen's mode word, its
four modes and its bits, the sizes in pixels, the palettes, the frame
counter, the sprites, the keys held down, and the joysticks the values of DEVICES.md
§1.10 to §1.13, §13, and §14, and that `lib.nasm` and `libc/src/nice.c` have the same 16 colors of
`nice_palette_hires`, those of `colors.nasm` and orange.

`test/alignrule.py` checks the rule of ABI.md for `.ALIGN 2` in
`lib.nasm`, `muldiv_mpu.nasm`, `muldiv_soft.nasm`, and `float_fpu.nasm`:
one before each entry and before the head of each loop, and none
elsewhere. With `--test` it checks itself, on sources with one departure
from the rule each. `make test` of `bench/` runs it on `hand.nasm` and
`simple.nasm`.

Last, `test/float_fpu.py` checks `float_fpu.nasm` against exact
arithmetic. One program calls each of the 52 routines of the float
operations on special operands, each with each, and on 300 random ones:
values near the integers and the limits of the conversions, ties of the
rounding, cancellations, and long longs above 2⁵³ whose rounding to
`f32` needs the sticky bit. Each result must be the one wasm gives,
which the test computes exactly with the formats of
`emulator/test/fpu_model.py`, but that any NaN equals any other. A
comparison must give libgcc's result. It runs a second time with the code of nicewasm's
`--inline-fpu` in place of the calls: a wasm module with a function for
each routine, which does its wasm instruction, translated with that
option. A comparison there gives 0 or 1, which must be the test of the
routine's result. Each run pushes 14 values onto the FPU's stack before
the calls, as a caller may keep values there across a call. After the
calls the depth must be 14, with no stack fault, and the values must be
those it pushed. A second program calls the 36 routines of `math.h` the
same way, on 100 random operands each, with one value kept, as they use
up to 15. Their results must be those of `fpu_model.py`'s FPU, which
runs the same commands, with C's special cases of `pow` and `hypot`.
`float_fpu.py --seed N --count N` runs other seeds and sizes.

`make -C libc fuzz` needs clang. It runs `libc/test/fuzz_printf.py`,
which writes a C program with 300 random `printf` and `snprintf` calls,
with every flag, width, precision, length modifier, and conversion, of
integers and of doubles, and compares the output with a model of C's
`printf` in Python. It runs again with `--integer`, which calls `iprintf`
and `sniprintf` instead, and expects the float conversions as they
stand. `fuzz_printf.py [--integer] SEED COUNT` runs other seeds and
sizes. Then it runs `libc/test/fuzz_strtod.py`, which calls `strtod` and
`strtof` on 1000 random strings: long decimals, hex floats, exact
halfway cases between two doubles, subnormals, overflows, and the forms
that end a float early, such as `1e+`. It compares the bits, the bytes
taken, and `errno` with the exact value rounded in Python.
`fuzz_strtod.py SEED COUNT` runs other seeds and sizes.
Then it runs `libc/test/fuzz_math.py`, which calls each of the 60
functions of `math.h` on 1000 arguments: special values, random bits,
and random numbers in the function's usual range. The exact functions
must give the host libm's results, and the others must be within the
bounds of Math functions, above, of the true values, which it takes from
Python's `decimal` module or the host's libm, and give the host libm's
special values. `fuzz_math.py SEED COUNT [NAME...]` runs other seeds,
sizes, and functions, and `--errors` prints the largest error of each
function. `fuzz_printf.py` joins no float library,
as `printf` calls none. The top-level `make slow` runs `make -C libc
fuzz`.
