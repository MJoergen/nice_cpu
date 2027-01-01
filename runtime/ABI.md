# NICE C ABI

The calling conventions of the software for NICE, which the runtime library
implements. They are conventions, not hardware rules. The instruction set
is [ISA.md](../doc/ISA.md), and "ISA §9.1" refers to a section of it. The
WebAssembly mapping is [WASM.md](../translator/WASM.md).

These rules let separately written C and assembly code call each other. Compilers, runtime libraries, and assembly code that calls or is called from C must follow them.

**Data types.** A byte is one word, so `CHAR_BIT` is 32 and `sizeof` counts words.

| Type | Words | Notes |
|---|---|---|
| `char`, `signed char`, `unsigned char` | 1 | Plain `char` is signed. |
| `short`, `int`, `long`, and their unsigned forms | 1 | |
| `_Bool` | 1 | 0 or 1. |
| Enumerations | 1 | Same as `int`. |
| Pointers, `size_t`, `ptrdiff_t` | 1 | A pointer is a word address. `size_t` is `unsigned int`, and `ptrdiff_t` is `int`. |
| `long long`, `unsigned long long` | 2 | |
| `float` | 1 | IEEE 754 single precision. |
| `double`, `long double` | 2 | IEEE 754 double precision. |

- C translated from wasm ([WASM.md](../translator/WASM.md)) has wasm32's types instead, where `long double` has 128 bits. nicewasm rejects it, and `__int128` too ([translator/README.md](../translator/README.md)).
- No type has exactly 8 or 16 bits, so `<stdint.h>` has no `int8_t`, `int16_t`, `uint8_t`, or `uint16_t`. `int32_t` is `int`, and `int64_t` is `long long`.
- A value of two words has its low word at the lower address. In a register pair, the lower-numbered register holds the low word.
- Every type has an alignment of one word. Structure members follow each other in declaration order. The only padding is the unused part of a word that holds bit-fields. A union's size is the size of its largest member.
- Bit-fields are allocated from bit 0 upward within a word. A bit-field that does not fit in the rest of the current word starts a new word, and so does a member that is not a bit-field. A bit-field of width 0 ends the current word. A plain `int` bit-field is signed.
- The null pointer is 0. Word 0 holds the first instruction (ISA §8.1), so no C object is ever at address 0.

**Registers.**

| Register | Use | Preserved across a call |
|---|---|---|
| R0 | Zero | — |
| R1–R4 | Arguments and return value | No |
| R5–R6 | Scratch | No |
| R7–R11 | Variables | Yes |
| R12 | Frame pointer, FP, when a function uses one; otherwise a variable | Yes |
| R13 | Stack pointer, SP (ISA §9.1) | Yes |
| R14 | SR | The flags X, C, Z, N, and V no; F1, F0, and U yes |
| R15 | PC | — |

A function may change a preserved register only if it restores it before it returns. Only code whose purpose is to change F1, F0, or U may leave them changed.

**Calls.** A call pushes the address of the instruction after the call and then jumps. A return pops it into PC:

| Call | Code |
|---|---|
| To a label | `CALL label`, one word (ISA §5.3) |
| To a label out of reach of `CALL` | `ADD @--SP, 2, PC` then `MOVE PC, label` |
| Through a register | `ADD @--SP, 1, PC` then `MOVE PC, Rx` |
| Return | `MOVE PC, @SP++` |

The assembler writes these for `CALL target` and `RET` (ISA.md §10.1), and the runtime's sources use them. A `CALL` to a label reaches 2²⁰ words either way, and is an error farther away.

On entry to a function, mem[SP] is the return address. The return pops it, so after the call SP is the same as it was just before the call sequence.

**Arguments.**

- Arguments are assigned in order. A one-word argument goes in the next free register of R1–R4. A two-word argument goes in the next two free registers if both are free.
- Once an argument does not fit, it and all later arguments go on the stack. A structure or union argument always goes on the stack, so all arguments after it do too.
- In a call to a variadic function, every argument goes on the stack, the named ones included. The one exception is the hidden result address, which is always in R1 (see Return values).
- The caller pushes the stack arguments from last to first, so the first one ends up at the lowest address. A structure argument is copied onto the stack whole, with its first word at the lowest address. On entry, the first stack argument starts at mem[SP + 1], just above the return address.
- The caller removes the stack arguments after the call, for example with `ADD SP, SP, n`.
- In a call to a variadic or unprototyped function, a `float` argument is converted to `double` and passed as two words, as C requires. This applies to the arguments after the `...` and to every argument of an unprototyped call. `char` and `short` arguments need no code, because they are already one word.

**Return values.**

- A one-word value is returned in R1. A two-word value is returned in R1 (low word) and R2 (high word).
- For a function that returns a structure or a union, the caller passes the address of space for the result in R1, as a hidden first argument. The other arguments then start at R2, or on the stack in a call to a variadic function. The callee stores the result there and returns that address in R1.

**The stack.**

- SP points at the last word pushed, and the stack grows down (ISA §9.1). The ISA has no alignment rule, so neither does the stack.
- There is no red zone. A function does not rely on the words below SP after it calls another, which pushes onto them.

**Frames.** A function needs no frame pointer. If it uses one, it must build the frame this way. A debugger can then follow the chain of frames through the functions that use one:

                    MOVE    @--SP, R12      ; save the caller's FP
                    MOVE    R12, SP         ; FP points at the saved FP
                    SUB     SP, SP, n       ; n words for locals and saved registers
                    ...
                    MOVE    SP, R12         ; drop the locals
                    MOVE    R12, @SP++      ; restore the caller's FP
                    MOVE    PC, @SP++       ; return

| Address | Contents |
|---|---|
| FP + 2 + k | Stack argument word k |
| FP + 1 | Return address |
| FP | The caller's FP |
| FP − 1 to FP − n | Locals and saved registers, in an order the function chooses |

**Variadic functions.** Since every argument is on the stack, `va_list` is a pointer to the next argument word. `va_start` sets it to the word after the last named argument. `va_arg` reads the argument there and advances the pointer by its size in words.

**Symbol names.** The assembler's labels are case-sensitive, but they may not be mnemonics or register names (ISA §10.1).

- A C function or variable `name` with external linkage gets the label `_name`. So `main` is `_main`, and a C function called `move` does not clash with the mnemonic `MOVE`. Names with internal linkage are covered below.
- Every other label that the compiler emits contains a `.` (see Programs and units). No C identifier contains a `.`, so these cannot clash with external C names.

**Programs and units.** There is no linker. A program is one assembly file, made by joining the start-up code, the compiled units, the hand-written assembly files, the translated wasm module if there is one ([WASM.md](../translator/WASM.md)), and the runtime library, in the order that the [runtime README](README.md#joining-a-program) lists. Every label and `.EQU` name must therefore be unique in the whole program. The assembler rejects a second definition.

- Only the start-up code may use `.ORG`, because a `.ORG` in one file moves every file after it. Anything that must sit at a fixed address therefore belongs in the start-up code.

- Each compiled unit has a unit name, given when it is compiled, for example from the file name. It consists of letters, digits, and `_`, and it differs from the names of the other units in the program.
- The compiler's own labels are `L.unit.n`, for example `L.main.12`.
- A `static` function or variable at file scope gets the label `_name.unit`, for example `_count.main` for `static int count` in the unit `main`. A `static` variable inside a function gets one of the compiler's own labels.
- Two units that define the same external name both define `_name`, and the assembler rejects the program, as a linker would.
- Compiled and translated code writes R13 and R15 and defines no `.EQU` names. Hand-written files may define names such as `SP` and `PC`, but only one file may define each name. The examples in this section and in [WASM.md](../translator/WASM.md) use `SP` and `PC` for readability.

**Runtime routines.** NICE has no multiply or divide instruction, and no floating-point instructions. The compiler calls routines in the runtime library instead. They follow the rules above.

- There is one runtime library, shared by the C compiler and the wasm translator ([WASM.md](../translator/WASM.md)).
- A routine may be written in assembly, or translated from a library module ([WASM.md](../translator/WASM.md)).
- The labels of its routines start with `__`. Their C names start with `_`, which C reserves for the implementation at file scope. The labels inside a translated library module start with `WL.` ([WASM.md](../translator/WASM.md)), which no C name can produce.
- The multiply and divide routines, for one-word integers and for `long long`, the bit counts, and `nice_isqrt64` (below) come in two versions: one that uses the math unit of [DEVICES.md §2](../doc/DEVICES.md#2-math-unit), and one in software for systems without it. A program contains exactly one of the two.
- The float routines use the FPU of [DEVICES.md §11](../doc/DEVICES.md#11-floating-point-unit), so a program that uses floats runs only on a system that has it. The same library holds most functions of the C library's `math.h`, at the labels `_name` of their C names, such as `_pow`.
- A routine written in assembly has `.ALIGN 2` (ISA §10.3) on a line of its own before each label that nothing falls into, as the instruction before it is a jump without a condition, a return, or data, and before each label that a `JMPR` jumps back to, the head of a loop. Nowhere else: not before a label that code falls into, where the padding would run. So the entries and the loop heads are at even addresses, which the pipelined core never reaches later than odd ones, and often a cycle sooner ([MICROARCH.md §3](../doc/MICROARCH.md#3-pipeline)), and a change in one routine moves the cycles of no other. Where the padding before a loop head would run, the code before it takes a word more instead, as `MOVE[L] R1, 256` does, which keeps its constant word (ISA §10.1). In the long forms of `niceasm --long` the `[L]` changes nothing, so a routine takes the same steps in both forms, which `test/quickrun.py` checks of the programs of `make test`. The start-up files and the trap report, `trapmsg.nasm`, have none, as their code runs once. `test/alignrule.py` checks the rule in the other files of the runtime and in the hand-written benchmarks of `bench/`, in `make test` of each: a routine without its `.ALIGN 2` moves the parity of nothing after it, so no run shows it. The translator puts the same `.ALIGN 2` in its code ([DESIGN.md](../translator/DESIGN.md)).
- The table lists the routines for one-word integers. The runtime library's README lists all routines, including those for `long long`, floating point, and conversions between them.

| Label | Result in R1 |
|---|---|
| `__mul` | R1 × R2, the low 32 bits. The same routine serves signed and unsigned operands. |
| `__div`, `__mod` | Signed R1 / R2 and R1 % R2, rounding toward zero as C requires. |
| `__udiv`, `__umod` | Unsigned R1 / R2 and R1 % R2. |

Division by zero is undefined in C, so these routines may return any value for it.

**The FPU.** A routine may use 8 values of the FPU's stack ([DEVICES.md §11.5](../doc/DEVICES.md#115-rules-for-programs)), and leaves the depth as it found it, so a caller may keep up to 8 values on the stack across a call. The routines of the float library for the functions of `math.h` that run a function of DEVICES.md §11.3, such as `_pow`, use up to 15, so a caller keeps at most one value across those. The FPU's flags are not preserved, and compiled and translated code never reads them.

**Device routines.** The runtime library also has routines for the devices of the emulator and the FPGA implementation, so that programs need not use their addresses. They are the console ([DEVICES.md §1](../doc/DEVICES.md#1-console-screen-and-read-counter)), the performance counters ([DEVICES.md §3](../doc/DEVICES.md#3-performance-counters)), the emulator's character screen at `0xFFFF0000` ([DEVICES.md §1](../doc/DEVICES.md#1-console-screen-and-read-counter)), the frame counter ([DEVICES.md §1.11](../doc/DEVICES.md#111-frame-counter)), the bitmap mode ([DEVICES.md §1.12](../doc/DEVICES.md#112-bitmap-mode)), the high-resolution mode ([DEVICES.md §1.13](../doc/DEVICES.md#113-high-resolution-mode)), the sprites ([DEVICES.md §13](../doc/DEVICES.md#13-sprites)), and the keys held down and the joysticks ([DEVICES.md §14](../doc/DEVICES.md#14-keys-held-down-and-joysticks)). Unlike the routines above, a program calls them by name, so they are ordinary C functions: `nice_putc` has the label `_nice_putc`. External C names that start with `nice_` are reserved for them.

| C declaration | What it does |
|---|---|
| `void nice_putc(int c)` | Writes bits 7..0 of `c` to the console, through `___putc_vector` (below). |
| `int nice_getc(void)` | Waits for the next input byte from the console and returns it, 0 to 255. Returns −1 once the line's input has ended ([DEVICES.md §1](../doc/DEVICES.md#1-console-screen-and-read-counter)); a keyboard's bytes may still come after that. |
| `int nice_pollc(void)` | Like `nice_getc`, but returns −2 at once if no byte is waiting. |
| `void nice_print(const char *s)` | Writes the characters of `s` up to its first 0 to the console, with no newline, through `___putc_vector`. In assembly, one character per word. The C library's `nice_print` takes the bytes of a C string instead (runtime/README.md). |
| `unsigned long long nice_cycles(void)` | The cycle counter. |
| `unsigned long long nice_instructions(void)` | The instruction counter. |
| `unsigned nice_isqrt64(unsigned long long x)` | floor(√x), with `ISQRT64_Q` of the math unit ([DEVICES.md §2](../doc/DEVICES.md#2-math-unit)), or in software without it. |
| `void nice_screen_put(int col, int row, int c)` | Writes `c`, the character in bits 7..0 and its colors above ([DEVICES.md](../doc/DEVICES.md) §1), to column `col`, 0 to 79, of row `row`, 0 to 31. |
| `void nice_screen_clear(void)` | Writes a blank in white on black, `0x000FFE20`, to each of the screen's 2560 words: the colors a board's monitor writes in, so that a cursor, which swaps the colors of its cell, shows on the blank ([DEVICES.md §1.4](../doc/DEVICES.md#14-cursor)). Its foreground's blue is `0xE`, so that it has no underline with the attributes of [DEVICES.md §1.1](../doc/DEVICES.md#11-screen) on. `nice.h` names the word `NICE_SCREEN_BLANK`. |
| `unsigned nice_frame_wait(void)` | Waits for the frame counter to change, and returns its new count. |
| `void nice_bitmap_copy(const void *frame)` | Copies the 20480 words of `frame` to the screen of the bitmap mode, `0xFFFF0000`–`0xFFFF4FFF`. In assembly, `frame` is a word address. The C library's takes the address of the bytes of a C array instead, a multiple of 4, as the bytes of the pixels are packed 4 to a word (runtime/README.md). A program that shows a frame without tearing calls `nice_frame_wait` first, and then `nice_bitmap_copy` at once ([DEVICES.md §1.12](../doc/DEVICES.md#112-bitmap-mode)). |
| `void nice_palette_default(void)` | Loads the palette of the bitmap mode with the colors of RGB 3-3-2: pixel value v has the red of bits 7..5, the green of bits 4..2, and the blue of bits 1..0, each made a byte, n × 255 / 7 rounded for 3 bits and n × 85 for 2. |
| `void nice_hires_copy(const void *frame)` | Copies the 40960 words of `frame` to the screen of the high-resolution mode, `0xFFFF0000`–`0xFFFF9FFF`, as `nice_bitmap_copy` does. In assembly, `frame` is a word address, and in the C library a multiple of 4 bytes, 8 pixels of 4 bits to a word, the leftmost in bits 3..0. |
| `void nice_palette_hires(void)` | Loads the first 16 colors of the palette, those of the high-resolution mode: the 15 colors that the runtime names, in their order, from black, and orange, `0xFF8800` (runtime/README.md). The other colors stay as they are. |
| `void nice_row_palettes_copy(const unsigned *palettes)` | Copies the 512 words of `palettes`, the palette of each row of the high-resolution mode, 0 to 15, to `0xFFFD3000`–`0xFFFD31FF` ([DEVICES.md §1.13](../doc/DEVICES.md#113-high-resolution-mode)). In assembly, `palettes` is a word address. The C library's takes the address of a C array of `unsigned`. A program calls it right after `nice_frame_wait`. |
| `int nice_sprites_on(unsigned mode)` | Writes `mode` with bit 8 set to the mode word and reads it back. Returns 1 if the word kept it, so that the screen shows in `mode` with the sprites; or else writes `mode` alone, and returns 0, as the system has no sprites ([DEVICES.md §13.3](../doc/DEVICES.md#133-programs)). `mode` must be one that the system has: with `NICE_MODE_ATTRS` on a system without the attributes, both writes write 0, and it returns 0 whether the system has the sprites or not. So a program finds the attributes first, with a write of `0x200` read back (DEVICES.md §1.10). |
| `void nice_sprite_move(int n, int x, int y)` | Puts sprite `n`, 0 to 127, at `x` and `y` on the grid of 640×512, bits 15..0 of each, with one store. |
| `void nice_sprite_show(int n, int b)` | Shows sprite `n` with bitmap `b`, 0 to 127, ORed with the bits 13..8 of the control word, `NICE_SPRITE_MIRROR_X` to `NICE_SPRITE_8BIT`, a width, `w * NICE_SPRITE_WIDTH`, and a height, `h * NICE_SPRITE_HEIGHT`, which the system keeps if it has them (DEVICES.md §13.1). |
| `void nice_sprite_hide(int n)` | Hides sprite `n`. |
| `void nice_sprite_bitmap(int b, const unsigned *bitmap)` | Copies the 128 words of `bitmap` to bitmap `b`, 0 to 127: 32 rows of 4 words, 8 pixels of 4 bits a word, the leftmost in bits 31..28. The 256 words of an image of 8 bits a pixel (DEVICES.md §13.1) take two calls, for an even `b` and for `b` + 1. In assembly, `bitmap` is a word address. The C library's takes the address of a C array of `unsigned`. |
| `void nice_sprite_palette(int n, const unsigned *colors)` | Copies the 16 colors of `colors`, `0x00RRGGBB`, to the palette of sprite `n`. Color 0 is copied too, though index 0 is transparent. A sprite of 8 bits a pixel does not use them, but the palette of the bitmap mode. In assembly, `colors` is a word address. |
| `int nice_keys_present(void)` | Writes 0 to the signature of the keys held down and reads it back. Returns 1 if it reads `0x4B455953`, as the system has the keys, or else 0 ([DEVICES.md §14.3](../doc/DEVICES.md#143-programs)). |
| `int nice_key_down(int id)` | Returns 1 while the key with the USB HID usage ID `id`, 0 to 255, is held, or else 0 ([DEVICES.md §14.1](../doc/DEVICES.md#141-memory)). |
| `int nice_joys_present(void)` | Writes 0 to the signature of the joysticks and reads it back. Returns 1 if it reads `0x4A4F5953`, as the system has the joysticks, plugged in or not, or else 0 (DEVICES.md §14.3). |
| `unsigned nice_joy(int n)` | Returns the word of joystick `n`, 1 or 2, with a bit for each switch that is held: bit 0 up, 1 down, 2 left, 3 right, and 4 fire, or 0 for any other `n` (DEVICES.md §14.1). |

- Each routine makes the data accesses that its device needs, and no others. `nice_getc` reads the console until a byte is there or the input has ended; `nice_pollc` reads it once.
- `nice_putc` and `nice_print` write through `___putc_vector`, a word of the start-up code (Start-up) that holds the address of the routine that writes one character. It starts as `___console_putc`, which writes bits 7..0 of R1 to the console, and the start-up code of a program under a monitor (below), or an assembly program itself, may store another routine in it. That routine follows these rules, takes the character in bits 7..0 of R1, and may change R1–R6 and the flags, so `nice_putc` and `nice_print` may too; `___console_putc` changes nothing. The input has no vector: the console's input is the line and the keyboard both, in the emulator's window and on a board.
- `nice_cycles` and `nice_instructions` read the low word and then the high word, as [DEVICES.md §3](../doc/DEVICES.md#3-performance-counters) describes.
- The screen routines write ordinary memory on the emulator. On a system without a screen, the writes are ignored or land in RAM. With the emulator's option `-2004`, the screen is at `0x400`, and these routines do not reach it.
- `nice_hires_copy` writes the words up to `0xFFFF9FFF`, which are memory on the emulator in every mode. On a system without the high-resolution mode they may be anything, so a program finds the mode first ([DEVICES.md §1.13](../doc/DEVICES.md#113-high-resolution-mode)).
- `nice_frame_wait` never returns on a system without the frame counter, where its word is memory, such as the simulation of the FPGA core.
- `nice_key_down` reads what a system without the keys has at their words, such as RAM. A program calls `nice_keys_present` first, and `nice_joys_present` before `nice_joy` in the same way.

**Start-up.** The start-up code sits at address 0. It sets SP to one past the highest word the program may use, so that the first push lands on that word. If the program has a wasm module, it then calls `___wasm_start` ([WASM.md](../translator/WASM.md)). The runtime library has two versions of the start-up code, one with this call and one without, and a program uses the version that matches it. A third, `start_wasm_trap.nasm`, is the one with the call, and its `___wasm_trap_vector` holds the trap report of `trapmsg.nasm` ([runtime README](README.md)). Then the start-up code calls `_main` with R1 = 0 and R2 = 0, so a `main(int argc, char **argv)` sees no arguments and a null `argv`. After `main` returns, the start-up code executes `HALT` with `main`'s return value still in R1. `exit(status)` is the routine `_exit`, which every start-up file defines: in these three, that same `HALT`, with the status in R1, so a program ends the same way from anywhere. Static data gets its initial values when the program image is loaded. Reset does not restore them. A wasm module whose code runs from a ROM is the exception: its static data is in RAM, and `___wasm_start` gives it its initial values ([WASM.md](../translator/WASM.md), Code in a ROM).

The start-up code also holds the two words that the runtime library jumps through: `___putc_vector` (Device routines) and the wasm trap vector `___wasm_trap_vector` ([WASM.md](../translator/WASM.md)), which every start-up file defines, as a library module may trap in a program without a wasm module. The other files of the runtime library hold no word that is written, so that a system whose code runs from a ROM, with start-up code of its own, can put the vectors in its RAM.

**Programs under a monitor.** A system may boot from a monitor in a ROM at the bottom of memory and load programs into the RAM above it, as QNICE-FPGA does and as the monitor of [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65) does (MJoergen/NiceMonMEGA65#24). The ROM sits at 0, with the size that the system gives it, and a program for the monitor is assembled at `0x40000`, with `start_mon.nasm`, `start_wasm_mon.nasm`, or `start_wasm_trap_mon.nasm` in place of the three files above. The monitor's loader puts the image in memory, which initializes the static data and the wasm linear memory, so a program runs once per load. The monitor runs the program as a subroutine (ISA §9.1) on its own stack: it pushes a return address and jumps to `0x40000`, with these registers:

On a system whose RAM of 2^N words repeats through the address space ([DEVICES.md §8](../doc/DEVICES.md#8-systems-built-on-the-fpga-core)), `0x40000` is the RAM's first word for every N up to 18, so the program has all of the RAM, the words under the ROM included, whatever the size of the ROM. A `JMP` or a `CALL` reaches 2²⁰ words (ISA §5.3), so the monitor calls the program in one word, and a program that ends below `0x100000` reaches the monitor's entries at 0 in one word too.

| Register | At entry |
|---|---|
| SP | The monitor's stack. The program may use the words from `0x40000` up to, but not including, this SP, and must leave room below it for the stack, which it shares with the monitor. The monitor says how much. On a system whose RAM repeats through the address space, the SP is an alias of the top of the RAM, so "up to the SP" means up to the RAM word of its low N bits, which is `0x40000` plus that word: with 64K words an SP of `0xFFFFEFxx` is the word `0xEFxx`, at `0x4EFxx`, and with 128K words `0x1EFxx`, at `0x5EFxx`. |
| R1 | The monitor's putc routine, or 0 to leave the output on the console. The start-up code stores a nonzero R1 in `___putc_vector` (Device routines), so that `nice_putc`, `nice_print`, and the C library's output, `printf` included, reach the monitor's screen. |
| R2, R3 | `argc` and `argv`, which the start-up code passes to `main` in R1 and R2, where the start-up code at 0 passes 0 and 0. |

So the start-up code does not set SP: it saves it and jumps to `main` with `JMP _main`, a tail call, so that `main` returns to the monitor with `MOVE PC, @SP++`, with its return value in R1, instead of the start-up code executing `HALT`, which would stop the processor until reset. `exit(status)` restores the saved SP and returns the same way, from anywhere, with the status in R1. On either return the monitor may rely on SP and R1 and on nothing else: `exit` discards the frames below it, so R7–R12 are not restored, and the flags, F1, F0, and U may have changed. A wasm trap halts the processor, as elsewhere, after the trap report's line through `___putc_vector` if the program has the report; a program that wants the monitor back instead stores a handler of the monitor's in `___wasm_trap_vector` ([WASM.md](../translator/WASM.md)). The program may use nothing below `0x40000`: a write to the ROM is dropped, so a stack or data there is lost, and on a system whose RAM repeats, the RAM below `0x40000` is the program's own words again. What else the monitor offers, such as its routines, is documented with the monitor; a program calls them through stubs in a file of the monitor's, joined with the program. `nicebuild.py --monitor` builds such a program ([translator README](../translator/README.md)).

**Routines for a host.** A program that is running may load a file of functions beside itself and call them, as the BASIC of [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65) does with its `USR`. The program is the host, and the functions are its routines. The file is assembled at an address that the host gives it, and its start-up code begins there with a table of entries, one word for each function: entry *i*, counted from 0, is at that address plus *i*. The host calls an entry as it would call the function, by the rules above but for the FPU's stack (below), with the arguments in R1–R4 and on the stack, and it gets R7–R13 back. So the host needs to know the address and the order of the functions, and nothing else of the file. There is no `main`.

The host's loader puts the image in memory, which initializes the static data, as a monitor's loader does. A wasm module must also be started, with `___wasm_start` ([WASM.md](../translator/WASM.md)), before a function of it runs, and no call of the host's marks that moment. So each entry sees to it. For a function `f` in a file at `0xB000`:

                    .ORG    0xB000
    ___entry.f
                    JMP     ___entries.0    ; the entry of f, at 0xB000
                    ...
                    .ALIGN  2
    ___entries.0
                    TST     @___entries.ready
            ?Z      CALL    ___entries.start
                    JMP     _f              ; a tail call: f returns to the host

`___entries.ready` is a word of the start-up code that is 0 in the image. While it is 0, the entry calls `___entries.start`, which calls `___wasm_start` with R1–R4, the arguments, kept, and then stores 1 in the word. So the module starts at the first call of an entry after a load, whichever entry it is, and a new load starts it again. Until then, the static data, the module's memory, and its globals keep their values from call to call. Once the module has started, an entry takes 4 steps: the table's jump, the test, the call that is skipped, and the jump to the function. The code of each entry has `.ALIGN 2` before it, as a routine has (Runtime routines), as it runs at each call.

- The routines run on the host's stack, and the host says how much room it has. A wasm module's own stack is in its memory, and so in the room of the file.
- The host keeps no value on the FPU's stack across a call of an entry, where the caller of a function may keep 8 (The FPU, above). The start of a wasm module that uses the FPU checks for it, which empties the FPU's stack and clears its flags ([WASM.md](../translator/WASM.md), Start-up). So the first call after a load loses what the host has there, and a later call does not.
- `_exit` is a `HALT`, with the status in R1, as in the start-up code at 0. A routine returns to its host by returning. A return to the host from anywhere, as `exit` returns to a monitor, would leave R7–R12 changed, and a host relies on them, as any caller of a function does.
- A wasm trap halts the processor, as elsewhere, after the trap report's line if the file has the report.
- `___putc_vector` holds `___console_putc`. The arguments take R1–R4, so no register carries a putc routine of the host's, as R1 does under a monitor. So the output of `nice_putc`, `nice_print`, the C library, and the trap report goes to the console, and a host that writes a screen through a routine of its own does not show it.
- A file that wants its host's putc routine, or a trap handler of the host's, stores it in the vector with a routine in assembly, joined with the file. A constructor of a C module may call that routine: `___wasm_start` runs the constructors, and so at the first call.

`nicebuild.py --entries` builds such a file, and writes its start-up code ([translator README](../translator/README.md#routines-for-a-host)).

**Example.** This function and call:

    int f(int a, int b, int c, int d, int e) { return a + e; }
    ...
    x = f(1, 2, 3, 4, 5);

compile to:

    _f              ADD     R1, R1, @1[SP]  ; e is the first stack argument
                    MOVE    PC, @SP++       ; return
                    ...
                    MOVE    @--SP, 5        ; e goes on the stack
                    MOVE    R1, 1           ; a to d go in registers
                    MOVE    R2, 2
                    MOVE    R3, 3
                    MOVE    R4, 4
                    CALL    _f              ; call f
                    ADD     SP, SP, 1       ; remove e
                    MOVE    @_x, R1         ; x = f(...)
