# NICE WebAssembly mapping

How nicewasm, the translator, maps WebAssembly to NICE. It builds on the C
ABI of [ABI.md](../runtime/ABI.md). The instruction set is
[ISA.md](../doc/ISA.md), and "ISA §8.2" refers to a section of it. This
file is the contract that `nicewasm` implements. To build and run
programs, read the [translator README](README.md).

Rust and Zig assume 8-bit bytes, so they cannot use the C ABI's one-word `char` ([ABI.md](../runtime/ABI.md)). Instead, their compilers emit a wasm32 WebAssembly module, and a translator turns the module into NICE assembly. Clang can do the same for C code that needs 8-bit bytes. These rules say how a module maps onto NICE, so that translated code, C code, and assembly code can work together.

The WebAssembly specification defines what each wasm instruction does. A translator must keep those results, except where this section says otherwise. Which wasm features a translator supports is up to the translator, and its README must list them. A program contains at most one wasm module, not counting library modules.

**Library modules.** Runtime routines ([ABI.md](../runtime/ABI.md)) may be compiled to wasm, for example from compiler-rt, and translated as a library module. A library module differs from a program's module in these ways:

- The translator is given a name for it, which is a C identifier. The labels the translator makes for itself start with `WL.name.` instead of `W.`, for example `WL.lib.f3`, so that the labels of two library modules cannot clash.
- Each exported function gets the label `_name`, including when the name starts with `_`. So the export `__divdi3` gets the label `___divdi3`.
- It has no start function, it does not export `__wasm_call_ctors`, and it uses neither `memory.size` nor `memory.grow`. The translator rejects one that does, and it emits no `___wasm_start`.
- Its memory and its globals are its own, separate from those of the program's module. Compilers use them for a stack, for example to pass 128-bit values. The memory is at the label `WL.name.memory`. Its words are part of the program image, with the values that its data segments give and 0 elsewhere, like C static data ([ABI.md](../runtime/ABI.md)).
- The translator reserves only the start of the memory, as much as the module's stack and data need. It chooses the size, for example from the initial value of the stack pointer. A whole page of 16384 words would cost more RAM than the routines themselves. An access past the reserved part traps as out of bounds (code 2), unless the bounds checks are left out.

Its imports follow the rules of a program's module (Imports and exports, below). It may, for example, import `nice_isqrt64` from `env`.

A program may contain any number of library modules. They go with the runtime library, after the program's module.

**Values.**

| Wasm type | Words | Same as the C type ([ABI.md](../runtime/ABI.md)) |
|---|---|---|
| `i32` | 1 | `int` or `unsigned int` |
| `i64` | 2 | `long long` or `unsigned long long` |
| `f32` | 1 | `float` |
| `f64` | 2 | `double` |

**Linear memory.** Linear memory is byte-addressed. It is stored four bytes to a word, starting at a word address chosen by the translator:

- Byte address *b* is bits 8·(*b* mod 4) + 7 to 8·(*b* mod 4) of the word at `MEMBASE` + ⌊*b* / 4⌋. Byte 0 of a word is its least significant byte, as in `.ASCII_B` (ISA §10.3).
- Wasm is little-endian, so an `i32` at a byte address that is a multiple of 4 is exactly one NICE word. An `i64` there is two words, low word first, as in [ABI.md](../runtime/ABI.md).
- A page is 65536 bytes, or 16384 words. The translator reserves words for the memory up to a cap. The cap is at least the module's initial size and at most its maximum size, if it declares one. The translator chooses it, for example by an option, because a module may declare a maximum that no NICE system has room for. `memory.grow` returns −1 if the new size would pass the cap.
- A translator may offer to reserve only the start of a program's memory, as it does for a library module and for code in a ROM (below). A memory is a whole number of pages, so a small program would otherwise reserve 16384 words, though it uses far fewer. The reserved part has no page count, so the module then uses neither `memory.size` nor `memory.grow`, and the translator rejects one that does. Its allocator finds the end of the memory with `nice.heap_end` instead, and `nice.grow` fails (The module `nice`, below). An access past the reserved part traps as out of bounds (code 2), unless the bounds checks are left out. A valid module may access any byte below its memory's size, so the translator does this only when it is asked to.
- The words that active data segments set are part of the program image, like C static data ([ABI.md](../runtime/ABI.md)), unless the code runs from a ROM (Code in a ROM). The translator reserves the rest of the memory with `.RES` (ISA §10.3), so it is not in the image. Wasm requires new memory to be 0, so `___wasm_start` sets the initial pages, or their reserved part, to 0, except the words that data segments set, and `memory.grow` sets each new page to 0.
- The label `___wasm_memory` is `MEMBASE`, so C code can declare the memory as `extern unsigned __wasm_memory[];`.

Memory accesses must give the results wasm defines:

- An access may be at any byte address. The alignment hint in the instruction is not a promise, so an access that crosses a word boundary must still work. A translator may use a faster path when the address turns out to be a multiple of 4. A translator may also offer an option that takes the hint of an access of 2, 4, or 8 bytes as a promise: an access of 4 or 8 bytes whose hint is 4 bytes or more is then taken to be at a multiple of 4, and an access of 2 bytes whose hint is 2 at a multiple of 2. If it is not, it reads or writes the word or the halfword that holds its first byte.
- A translator may offer an option to access the memory through the byte windows of [DEVICES.md §9](../doc/DEVICES.md#9-byte-windows). The program then runs only on a system that has them, and the memory must lie in the words that they reach, below `0x04000000`. The translator refuses a memory of more than 4096 pages, which cannot, and its start-up code, which does not know where the assembler puts the memory, traps with code 8 (Traps) if the memory lies beyond them. An access that the windows cannot do whole, such as a word that is not at a multiple of 4, keeps the code it has without them.
- A store that changes only part of a word reads the word, changes the bytes, and writes it back. Narrow stores do this, and so do `i32` and `i64` stores that are not at a multiple of 4. The read and the write are two accesses, and nothing writes the word between them, as NICE has no interrupts.
- An access that goes past the end of the current memory size traps. A translator may offer an option to leave out these checks. Then an access whose bytes are all in the memory is as with the checks, and one that goes past the end, also when base + offset passes 2³², reads or writes NICE words that this file does not define, in or out of the memory.

**Code in a ROM.** A program's module may run from a ROM, as the code of a monitor does. A write to a ROM is dropped, so the words that the module writes cannot be in the program image. The translator then puts them in RAM, at an address that it is given:

- The mutable globals come first, and then the linear memory. Their labels name those addresses, with `.EQU` (ISA §10.3), so the code that uses them is the same. `___wasm_memory` is still `MEMBASE`.
- The label `___wasm_ram_end` is the word after the last, so that the system can check that the words fit where it put them.
- Their initial values are in the image, as a copy: the mutable globals' values, and the words that active data segments set. `___wasm_start` copies them to RAM and sets the rest of the memory to 0 (Start-up). RAM does not keep its words over a power cycle, so the system calls `___wasm_start` at every start, also after a reset that leaves RAM alone, so that the module starts fresh.
- As for a library module, the translator reserves only the start of the memory, as much as the module needs. Static data that is 0 at the start, such as C's `.bss`, is in no data segment, so the translator may need to be told the size, or the end of that data. An access past the reserved part traps as out of bounds (code 2), unless the bounds checks are left out.
- The module uses neither `memory.size` nor `memory.grow`. The translator rejects one that does. `nice.heap_end` and `nice.grow` take their place (The module `nice`).
- The immutable globals, the table of `call_indirect`, and the code are only read, so they stay in the image.
- A library module keeps its memory and its globals in the image, so a program whose module runs from a ROM contains no library module.

The start-up code of [ABI.md](../runtime/ABI.md) holds the vectors that the runtime library jumps through, so a system that runs code from a ROM has start-up code of its own, which puts them in its RAM.

**The module `nice`.** Linear memory cannot reach I/O devices or the rest of NICE memory, a module with only the start of its memory reserved has no page count to ask for, and a module has only byte addresses into its memory, where a routine in assembly takes word addresses. A module does all three through these imports from the module `nice`. The translator replaces each call with the code shown:

| Import | Wasm type | Code |
|---|---|---|
| `nice.peek` | `(i32) -> i32` | `MOVE R1, @R1`: read the NICE word at the given word address. |
| `nice.poke` | `(i32, i32) -> ()` | `MOVE @R1, R2`: write the second argument to the NICE word at the first. |
| `nice.heap_end` | `() -> i32` | The end of the memory in bytes: its size in pages times 65536, or the size of the reserved part where only the start is reserved. |
| `nice.grow` | `(i32) -> i32` | `memory.grow` by the given pages, or −1 where only the start of the memory is reserved, also for 0 pages. |
| `nice.base` | `() -> i32` | `MOVE R1, ___wasm_memory`: `MEMBASE`, the word address of byte 0 of the memory. |

`peek` and `poke` exist to reach devices, so the ISA §8.2 rule for data accesses applies to them as to any instruction. Each call is performed exactly once and in program order, even when the result of a `peek` is not used.

In Rust, they are declared in an `extern "C"` block with `#[link(wasm_import_module = "nice")]`. In Zig, they are `extern "nice" fn peek(addr: u32) u32` and `extern "nice" fn poke(addr: u32, val: u32) void`. Zig must use `u32`, because the I/O addresses `0xFFFFFF00`–`0xFFFFFFFF` do not fit in an `i32`. Both types become `i32` in wasm.

`heap_end` and `grow` exist for allocators, which then work wherever the memory lies: in a whole memory, in a reserved part, and in RAM for code in a ROM.

`base` exists for routines in assembly that take a word address, such as `_nice_bitmap_copy` of the runtime library ([ABI.md](../runtime/ABI.md)), imported from `env`. The word that holds byte *b* of the memory, at a multiple of 4, is `base() + b / 4`. `MEMBASE` is a constant, also for code in a ROM, whose memory is in RAM, and in a library module, whose memory is its own, at `WL.name.memory`.

The translator rejects a call of `heap_end`, `grow`, or `base` in a module that has no memory.

**Functions and calls.** A wasm function is a [ABI.md](../runtime/ABI.md) function whose parameter and result types are the C types in the table above:

- Parameters go in R1–R4 and on the stack, by the [ABI.md](../runtime/ABI.md) rules for a function that is not variadic.
- Results go in registers by the same rules that would apply if they were arguments. A function with no result returns nothing. The translator rejects a function type with more than one result; a block type may have several (translator README, Not supported).
- R7–R13 and SR's F1, F0, and U are preserved, as in [ABI.md](../runtime/ABI.md).
- Wasm locals and the wasm operand stack live in registers and in the function's frame on the NICE stack (R13).
- A tail call, `return_call` or `return_call_indirect`, ends the function and calls the callee in its place. The callee's results must have the types of the function's. The function drops its frame and restores R7–R12 first, and then jumps to the callee without pushing a return address, so the callee returns to the function's caller, and the NICE stack does not grow. The callee's stack arguments go into the words of the function's own, which the caller drops after the return ([ABI.md](../runtime/ABI.md)). So a callee with more words of stack arguments than the function has cannot be reached this way. The translator then calls it and returns its results, and the stack grows by a frame.

The module's own stack is separate. Compilers for wasm keep the variables whose address is taken in linear memory, below the global `__stack_pointer`. That stack is ordinary module data, and the translator gives it no special treatment.

**Globals.** Each global is one word, or two for `i64` and `f64`, at a fixed address chosen by the translator. It starts with the value the module gives it.

**Tables and indirect calls.**

- Each entry of table 0 is two words: the address of a function, and a number for the function's type. Two types with the same parameters and results get the same number. An empty entry has address 0.
- `call_indirect` traps if the index is past the end of the table, if the entry is empty, or if its type number differs from the type of the call. Otherwise it calls the address with the "through a register" sequence of [ABI.md](../runtime/ABI.md). `return_call_indirect` makes the same checks, with the same traps, and then makes a tail call of the address (Functions and calls).
- A wasm function pointer is an index into this table, not a NICE address.

**Traps.** A trap jumps through the word `___wasm_trap_vector`, with `MOVE PC, @___wasm_trap_vector`. R1 holds a code, and R2 holds the address of the first NICE instruction of the code for the wasm instruction that trapped:

| R1 | Cause |
|---|---|
| 1 | `unreachable` |
| 2 | Memory access out of bounds |
| 3 | Integer division or remainder by zero |
| 4 | Integer overflow: `div_s` of the most negative value by −1 |
| 5 | Conversion of a float to an integer that cannot represent it |
| 6 | `call_indirect` or `return_call_indirect`: index past the end of the table, or an empty entry |
| 7 | `call_indirect` or `return_call_indirect`: type mismatch |
| 8 | The memory lies beyond the words that the byte windows reach, found by the start-up code of a program translated to use them (below). R2 is the address of the check. |
| 9 | The system has no FPU, found by the start-up code of a program that uses it (Start-up). R2 is the address of the check. |

nicewasm may copy or move the code of an instruction. R2 then points at the first instruction of the original code, not of the copy. The code of a neighboring access may lie between that instruction and the rest of the code of the instruction that trapped.

The start-up code of [ABI.md](../runtime/ABI.md) defines `___wasm_trap_vector` and starts it with the address of the runtime library's default handler, `___wasm_trap`. The handler is the reserved control word `0x0FE00000` (ISA §5.3), so the processor halts with R1 and R2 as the trap left them. Unlike a `HALT`, this halt cannot be mistaken for the normal end of the program. The emulator reports it as an abnormal halt. A program built with `nicebuild.py` installs a handler that first writes the code and address to the console ([runtime README](../runtime/README.md)). A label may be defined only once ([ABI.md](../runtime/ABI.md)), so a program cannot replace `___wasm_trap`. Instead, it installs its own handler at run time by storing the handler's address in the vector:

                    MOVE    @___wasm_trap_vector, handler

The handler and this store are NICE assembly, joined with the program, as in `runtime/trapmsg.nasm`. Wasm code cannot install a handler. It cannot name the vector, which is not in linear memory, and a wasm function pointer is a table index, not the NICE address that the vector holds.

A handler is entered by a jump, not a call, so mem[SP] is not a return address, and SP is wherever the trapping function left it. A handler must therefore not return.

Running out of NICE stack is not detected, unlike in wasm. What happens then is undefined. `niceemu --stack` reports how deep the stack went ([emulator/README.md](../emulator/README.md)), and a watchpoint of the debugger can guard the end of the program ([debugger/README.md](../debugger/README.md)).

**Imports and exports.**

- An exported function or global whose name is a C identifier gets the label `_name`, as in [ABI.md](../runtime/ABI.md). So C code calls an exported wasm function `sum` as `sum`. Names that start with `_` are reserved for the runtime library ([ABI.md](../runtime/ABI.md)), so they get no label, and neither do names that are not C identifiers.
- A function imported from the module `env` is the [ABI.md](../runtime/ABI.md) function `name`, at the label `_name`. So the C library's `exit` is the start-up code's `_exit`, which ends the program as a return from `main` does, or halts in routines that a host calls ([ABI.md](../runtime/ABI.md), Routines for a host), and its `nice_putc` is the runtime's `_nice_putc`. Rust, Zig, and clang put their `extern` functions in `env` unless told otherwise.
- The translator rejects an import from `env` whose name starts with `_`. Such names are reserved for the runtime library ([ABI.md](../runtime/ABI.md)), and the translator calls the routines it needs itself. Clang imports them for routines that the runtime library does not have, such as `__multi3` for `__int128` and `__addtf3` for `long double`.
- The translator accepts only function imports from `env`, and only `peek`, `poke`, `heap_end`, `grow`, and `base` from `nice`. It rejects every other import. This includes imported globals, memories, and tables, such as those that `--import-memory` or position-independent code produce.
- Labels that the translator makes for itself start with `W.`, for example `W.f12` for function 12. They cannot clash with C names, or with the C compiler's labels, which start with `L.`.

**Pointers at the boundary with C.** A wasm pointer is a byte address in linear memory. A C pointer is a word address. Wasm has no pointer type, so the translator cannot tell a pointer from a number, and it converts nothing. A pointer from wasm reaches C as an integer that holds a byte address, and the C code converts it:

- The C address of wasm byte address *p* is `__wasm_memory + p / 4`. This works only if *p* is a multiple of 4. C then sees the data packed four bytes to a word.
- To pass C data to wasm, it must be in linear memory. The byte address of the word at C address *q* is (*q* − `__wasm_memory`) × 4.
- Wasm code cannot reach C data outside linear memory, except through `nice.peek` and `nice.poke`.
- Only `i32`, `i64`, `f32`, and `f64` values cross the boundary. Clang and Rust pass a structure with a single scalar member in an `extern "C"` signature as that scalar. They pass any other structure as a pointer into linear memory, so C receives a byte address there too.
- Function pointers do not cross the boundary. A wasm function pointer is a table index, and a C function pointer is a NICE address.

**Runtime routines.** The translator uses the runtime library of [ABI.md](../runtime/ABI.md), which it shares with the C compiler. For `i32.mul`, and the `div` and `rem` of `i32` and `i64`, it uses the math unit of [DEVICES.md §2](../doc/DEVICES.md#2-math-unit) directly: it writes the operands to A and B, or C and D, and reads the result. With an option, for systems without the math unit, it calls `__mul`, `__div`, `__mod`, `__udiv`, `__umod`, and the `64` versions of the last four instead. Before a division or remainder, it checks the cases that wasm defines but C leaves undefined:

- division or remainder by zero traps (code 3)
- `div_s` of the most negative value by −1 traps (code 4)
- `rem_s` of the most negative value by −1 is 0.

Before it converts a float to an integer with `trunc`, it checks that the result fits. A NaN, or a value whose integer part does not fit, traps (code 5).

The routines for `i64` and floating point are in the same library and listed in its README. The float instructions call the float routines. With an option, for speed on a system with the FPU of [DEVICES.md §11](../doc/DEVICES.md#11-floating-point-unit), the translator writes the FPU's accesses for most of them inline instead: it pushes the operands, writes the command, reads the result, and pops it, as the routine would, so that the results are the routines' and the FPU's stack is left as it was ([DEVICES.md §11.5](../doc/DEVICES.md#115-rules-for-programs)). The conversions of an `i64` to `f32` still call their routines, which round through a sticky bit. Either way, the program needs the FPU, and its start-up code checks for it (Start-up).

**Other differences from NICE.**

- Wasm takes shift and rotate counts modulo 32, or 64 for `i64`. NICE uses the full count (ISA §5.2), so the translator must mask it first.
- NICE has no arithmetic right shift, so `i32.shr_s` becomes the two-instruction sequence of ISA §5.2.

**Start-up.** The start-up code is that of [ABI.md](../runtime/ABI.md). For a program with a wasm module, it calls `___wasm_start` before `_main`. For routines that a host calls, it calls `___wasm_start` at the first call of one of them after a load (Routines for a host, there).

- The translator always emits `___wasm_start`, a [ABI.md](../runtime/ABI.md) function with no arguments and no result. First it sets the memory to 0, as described under Linear memory, or for code in a ROM, copies the initial values of the globals and the memory to RAM and sets the rest of the memory to 0 (Code in a ROM). Then it calls the module's start function, if there is one. Then it calls `__wasm_call_ctors`, if the module exports a function of that name. Otherwise it just returns. The name starts with `_`, so the export gets no label of its own (see Imports and exports), and the translator calls it by its `W.` label.
- A module whose float instructions use the FPU of [DEVICES.md §11](../doc/DEVICES.md#11-floating-point-unit), through the float library or inline, or that imports from `env` a function of the C library's `math.h` that the float library holds, such as `pow`, runs only on a system that has it. So `___wasm_start` first checks for the FPU, after the check of the byte windows, if any. It writes `CLEAR 1` to `FPU_CMD`, 0 to `FPU_STATUS`, and 0 to `FPU_X_LO`, and then reads `FPU_STATUS`. With the FPU, that pushes +0 on an empty stack, and the status is `0x00320001`: a depth of 1, and X zero, whole, and fitting ([DEVICES.md §11.2](../doc/DEVICES.md#112-status)). Any other value traps with code 9 (Traps). Then it writes `CLEAR 1` again, so the stack is empty and the flags are clear when the program starts. A system without the FPU has ordinary memory or other registers at those words, and reads what was written there or what its registers hold. A library module does not check, so a program whose own module uses no floats does not check for a library module that does.
- Clang, Rust, and Zig emit no start function. Clang puts the calls to C++ constructors and `__attribute__((constructor))` functions in `__wasm_call_ctors`. Link with `--export=__wasm_call_ctors`, so that `___wasm_start` calls it once. Without the export, wasm-ld wraps each exported function in one that calls `__wasm_call_ctors` first, so the constructors run again on each call of an exported function. Rust and Zig need neither.
- Rust and Zig code supply `main` as an exported function, for example `#[no_mangle] pub extern "C" fn main() -> i32` in Rust or `export fn main() i32` in Zig.
- Clang and Zig both rename a `main` with no parameters to `__original_main`, and export a wrapper `main` of type `(i32, i32) -> i32` that ignores its arguments and calls it. So `_main` is the wrapper, and `__original_main` gets no label.

**Example.** With R1 holding a byte address *b*, and no bounds check:

    ; i32.load8_u
                    SHR     R5, R1, 2       ; word index b / 4
                    MOVE    R5, @___wasm_memory[R5]  ; the word that holds byte b
                    AND     R6, R1, 3       ; b mod 4
                    SHL     R6, R6, 3       ; bit position 8 * (b mod 4)
                    SHR     R5, R5, R6
                    AND     R1, R5, 0xFF

    ; i32.load, when b is a multiple of 4
                    SHR     R5, R1, 2
                    MOVE    R1, @___wasm_memory[R5]
