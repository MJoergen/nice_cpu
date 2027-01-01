# Decided against

Ideas that were weighed and dropped, with the reason, so that they are not
proposed again. The open items are the
[issues](https://github.com/MJoergen/nice_cpu/issues) of the repository.

- **Other register designs for the SD card** (#107). A data port whose
  cursor moves on every access, as QNICE-FPGA has: a read with a side
  effect needs a rule of its own for the debug link, and a memory page of
  the on-board debugger shown over it would eat the program's buffer. The
  buffer mapped as 128 words inside the I/O range: a board has only 64
  words of I/O left, so #244 mapped it in a block outside the range. A DMA
  engine that copies the sector to memory: it would be a third master on
  the data bus, which the core and the link share.
- **SD card commands that take time in the emulator** (#107), so that a
  program that does not wait for busy fails there as on a board. The
  simulation of the cores could not match the emulator's steps, and the
  trace diff of `make -C hdl test` would break at the first command.
- **The emulator's `NET_IP` as the address of `--link`** (#124). The
  emulator listens on `127.0.0.1` unless told otherwise, so the word would
  mean little, and a program that wrote it could not move the listener.
  `NET_IP` is a register that keeps what a program writes (DEVICES.md §6).
- **Taking the Vivado path from the environment only** (#61). `hdl/Makefile`
  keeps `/opt/Xilinx/2025.1/Vivado/bin/vivado` as the default of `VIVADO`,
  so `make timing` works as is where Vivado is installed there, and
  `make timing VIVADO=...` or the environment names another.
- **Version negotiation on the debug link** (#81), where a host asks the
  system to act as an older version. The rules of DEBUG.md §9 keep older
  hosts working without it, and it would add state to `debug_link.vhd` and
  its proofs.
- **A watchpoint that stops before the access** (#146). In the pipelined
  core the compare would sit on PREPARE's address path, which sets the
  clock, and PREPARE and WRITE would have to hold the access back, as
  for a breakpoint. A stop after the step is exact without them, and a
  host that wants the old value reads it before it enables the
  watchpoint. Only a device read with a side effect, such as the
  console's, cannot be caught before it.
- **A bank select at `0xFFFFFFF7` on the debug link** (#109), to make room
  for the hidden state and watchpoints in major 0. There is no lock
  between the host and a client in the system, so one could switch the
  bank under the other, and on a UART no connection resets it for a new
  host. The link's registers grew down to `0xFFFFFFD0` instead. A new
  major for the same room was dropped too: every host would have had to
  move at once.
- **A timing budget for the Nexys4DDR** (#57). The core alone misses 90
  MHz there by about 0.3 ns out of context (hdl/README.md), so only the
  in-system result counts. Add a guard only if a change meets the MEGA65
  budget and costs the Nexys4DDR its 90 MHz.
- **One block per notice in `TX_IDLE_ST`** of `debug_link.vhd` (item 6 of
  #53, §2.1). Folding the five blocks into one that sends the chosen kind
  touches the `i_out_*` proofs, and gains a few lines.
- **PR #36** (`RDSPC`, `RDSSR`, `WRSPC`, and `WRSSR`, control commands 4 to 7,
  to read and write the saved PC and SR from an interrupt routine). Closed on
  2026-10-26: the debug link's pause and single step (DEBUG.md §6) cover
  breakpoints and stepping from the host. The saved PC and SR went with
  the interrupts in `V3.0` (#162), and so did its branch,
  `claude/project-thread-k4m3qt`. Its commit, 3230277, stays reachable
  through the PR.
- **Annotated tags for `RC01` to `RC06`** (sixth review §1.1). They stay
  lightweight: re-tagging means force-pushing tags that others may have
  fetched. `RC06` was made by hand, before `release.py tag` was used. From
  `V1.0` on, `release.py tag` makes them, annotated.
- **Four ways to fewer pipeline stalls in translated code**, tried in the
  translator and dropped, measured with
  `bench/pipecycles.py`:
  - Moving an instruction up past a conditional jump, into the slot
    before a read, when its register is dead where the jump goes. It
    saved 3000 cycles, but the instruction then also runs on the taken
    path: bst ran 11116 more instructions, and strings took 1100 more
    cycles.
  - Sharing a compare by carrying the C flag to the next access, with no
    copy of the slow path. Other compares between the accesses mostly
    prevent it, and it saved 3000 cycles where the copy saves far more.
  - Hiding the math unit's wait on the interpreter's `MUL` by moving
    instructions between the operand writes and the result read. Only
    two or three register-only instructions can move, about 4000 of the
    70000 cycles, and they would cross a store and a trap's start label.
  - A pass that moves an earlier instruction down to break the address
    register and data bus stalls. It saved 721 cycles: the stalls that
    the model counts are the second table read of a byte load, which the
    bus delays anyway, and the pushes and pops of the hand-written
    runtime. Interleaving crc32's two byte loads gained nothing for the
    same reason.
- **Two simplifications of the pipelined stages** (issue #51, items 9 and
  10), each about three lines. WRITE's register write is in two
  branches, and merging them reshapes the re-timed WRITE paths; the
  second also keys the R15 flush on `u_v.wreg`, so that it does not wait
  for the write mux. DECODE's two refill branches could share a mux, but
  it would sit ahead of `first_kind` and lengthen the path from FETCH's
  words. Left alone in issue #54 for the same kind of reason: the math
  unit's two divide start blocks (a procedure would take six
  parameters), and reading the `_o` ports instead of their `_r` copies
  (it breaks the convention of every entity).
- **Further optimizations of nicewasm** (#73). Each needs more than
  the translator has, or gains too little:
  - Branch probabilities from a profile, to lay out diamonds and to
    decide which accesses share a compare. Nothing in the repository
    collects a profile or feeds one back.
  - Options for the two guesses that a profile would replace: the
    shorter arm of a diamond taken for the rarer one, and `SHARE_COST`
    and `SHARE_CHECKS` in `nicewasm.py`. An option that no one sets
    changes nothing, so one constant stays.
  - `@Rx++` for a pointer walk, as `hand.nasm` does, and range analysis
    to drop the bounds checks of counted loops. Both need loop analysis
    on an intermediate form, which nicewasm does not have. They belong
    in a compiler, which was decided against too (#66, below).
  - Overlapping the partial products of `__mul64` in
    `runtime/muldiv_mpu.nasm`. The math unit has one multiplier, and the
    routine is nine instructions, so it would save a cycle or two.

  The cost of taken jumps and loop back edges is a matter of jump
  prediction in the core (#60).
- **Speculative reads.** The waits they could remove are 0.006% and
  0.18% of the cycles (MICROARCH.md §5.3, HISTORY.md).
- **More timing fixes of the pipelined core** (issue #34): WRITE's
  decisions into the enables of PREPARE's and WRITE's registers, WRITE's
  ALU into its own next state, FETCH's next address from its ring, and
  `irq_ready_o` combinational from WRITE (HISTORY.md,
  [pipeline-timing.md](pipeline-timing.md)).
- **Python 3.7 for the hdl scripts.** They need Python 3.10 (`str | None`),
  as README.md says. Sixteen of them would need `from __future__ import
  annotations` for 3.7, and nothing asks for it (sixth review §1.5).
- **A condition or instruction for signed comparison.** A signed a < b
  takes two instructions, `?V XOR R14, R14, 0x10000000` and then `?N`,
  as ISA.md §9.2 shows and nicewasm does. It stays that way.
- **Board synthesis and an example design in this repository.** This
  repository stays FPGA-agnostic. The MEGA65 example design, with its
  synthesis, size, and clock speed, lives in the
  [NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65)
  repository (MICROARCH.md §10).
- **A macro facility in the assembler** (#93), `.MACRO` and `.ENDM`, so
  that a program could define `CALL` and `RET`. A text macro cannot pick
  the constant of a call, which is the size of the jump: 2 for a label
  and 1 for a register (ABI.md), so `CALL R2` would push the wrong return
  address. The two are pseudo-instructions of the assembler instead
  (ISA.md §10.1), which also settles the facility's open questions:
  names, conditions, labels in a body, nesting, and where an error is
  reported.
- **SIMD and exceptions in nicewasm** (#71). A `v128` would take four
  words and about 230 instructions, with nothing gained on a scalar
  32-bit CPU, and compilers emit SIMD only when asked (`-msimd128`).
  Exceptions come from C++ and from Rust with `panic=unwind`, which need a
  C++ library and Rust's std, neither of which the repository has.
  nicewasm rejects both.
- **C's `long double` and `__int128` in the runtime library** (#70). In
  wasm32 they are 128 bits, and clang calls routines such as `__addtf3`
  and `__multi3` for them. No program here uses them, Zig's `f128` and
  `u128` work because Zig puts its compiler_rt in the module, and the
  float routines alone would add much code to the library. nicewasm
  rejects the imports with a message that names the types
  (translator/README.md). The integer routines would be cheap to add from
  compiler_rt, as `float.zig` does, if a program ever needs `__int128`.
- **More pseudo-instructions** (#117): `INC` and a signed compare or
  branch. `INC x` would have to be `MOVE x++, x` to be one word, and
  with `[M]` its flags would describe the old value; `ADD x, x, 1` is
  right, and `DEC` is an instruction. A signed compare is three
  instructions and changes R14 through the `XOR` of ISA.md §9.2, too
  much to hide in one name. The assembler has `JMP`, `CMP`, `TST`,
  `PUSH`, `POP`, `CLR`, and `NOP` instead (ISA.md §10.1). #117 also
  left out a relative branch, which is two words as `JMP label` is;
  #154 added it as `JMPR`, since DECODE predicts only the relative form
  of a jump back (MICROARCH.md §5.4).
- **Dropping the `AND` of a word index without bounds checks** (#119).
  The `AND u, t, 0x3FFFFFFF` after t = i + c / 4 keeps an access right
  when the `i32.add` of `(i << s) + c` wraps modulo 2^32 and still gives
  an address in the memory, as with a negative c, or an i with high bits
  that the shift drops. Without it, bench.c would run about 6% fewer
  steps without checks, but WASM.md would have to let the translator
  assume that the arithmetic of an address does not wrap, which code with
  defined behavior in C, Rust, or Zig meets and wasm in general does not.
  The unchecked code stays exact for every access in the memory. What
  #119 took instead is the fold of an offset into the word operand
  (translator/DESIGN.md).
- **A stack check in each function's prologue** (#72), so that running
  out of NICE stack traps as in wasm. It costs code size and time in
  every call, and the stack has no fixed limit to check against: it runs
  from the start SP down to the end of the program image, which neither
  the core nor the tools know. The compiler's stack in linear memory has
  a size set at build time and lies below the module's data, so an
  overflow there wraps below 0 and traps as out of bounds while the
  bounds checks are on. Detecting a NICE stack overflow in the emulator,
  at no cost on the target, is #132.
- **Multi-result functions, passive segments, and reference types in
  nicewasm** (#104): function types with more than one result, passive
  data and element segments with `memory.init` and `data.drop`, the
  table instructions, and `ref.func`, `ref.null`, and `ref.is_null` in
  code. None of the toolchains of nicebuild.py emit them with its flags.
  Multi-result functions come only from LLVM's experimental multivalue
  ABI or hand-written wasm, passive segments from wasm-ld with threads,
  which NICE does not have, and the rest from Rust or Zig code that uses
  `externref` or tables directly. nicewasm rejects them with an error.
  Should a toolchain's wasm C ABI start to return several results, the
  issue holds the estimates and the design questions.
- **Two windows for the Ethernet frames** (#121), one on the frame at
  the head of the queue and one on the send buffer. Two windows of 8
  words fill the block of 16 and leave no word for the status, the
  lengths, and the chunk. One window with a select bit in `ETH_CHUNK`
  costs a program one write per 8 words when it copies a received frame
  into a reply (DEVICES.md §7).
- **`long double` as wasm32's binary128** (#130). Clang has no
  `-mlong-double-64` for wasm32, so the type is IEEE binary128, and each
  operation is a call such as `__multf3`. A prototype with Zig's
  compiler_rt routines linked into the program worked with no change to
  nicewasm, but all of them take 8210 words, and a divide 5100 steps.
  musl has true binary128 versions of the trigonometric functions only;
  its `expl`, `logl`, and `powl` call the double ones. Out of scope for a
  32-bit hobby CPU: `math.h` has no `long double` functions, and float
  formatting and parsing (#68) work in double.
- **A memory operand that takes a byte address** (#112), such as
  `@c[Rx>>2]` in the C bit of the ALU instructions that ignore it. It
  reaches only the word-index shift of word accesses and byte stores,
  about a third of the steps that the byte windows of DEVICES.md §9 save,
  and none of the cycles of byte loads, since a byte load is a SHIFT
  instruction, which has no C bit. It would be a further departure from
  the 1997 article, and a mux in PREPARE's address path. A mode bit in SR
  has no free bit, and a global mode would change `@R13++` too. The
  windows need no ISA change and leave `hdl/src` as it is.
- **Embench-IoT in `bench/`** (#74). Its harness and the benchmarks
  named in #74, such as `crc32` and `matmult-int`, are
  GPL-3.0-or-later, which the MIT license of this repository cannot take
  in. A port would live in a repository of its own. CoreMark (#143,
  Apache-2.0) gives the figure that small cores publish, and
  `bench/float.c` measures the float library.
- **A flag or an offset for local time in the clock** (#158). A bit of
  `CLOCK_STATUS` that says the clock keeps local time, or a register of
  the time zone's offset, would change `tod.vhd`, the emulator, and the
  boards, and NiceMonMEGA65 has no place to keep an offset across a
  reset. The system's documentation says which time it keeps (DEVICES.md
  §8 and §10). To revisit when a board gets NTP, which needs UTC.
- **A watchdog device that raises NMI** (#157). A system that runs
  unattended needs one to recover alone, and a NICE system runs with a
  person or a host on the debug link, which pauses a program that hangs
  (DEBUG.md §6). It would cost a block of the I/O range, and a device in
  the emulator and in `hdl/src` with its tests and proofs. Since `V3.0`
  NICE has no NMI (#162), so a watchdog would reset the system. To
  revisit when a system runs unattended.
- **`--monitor` as nicebuild's default** (#176), with `--standalone` to
  turn it off. A program built for a monitor starts at `0x8000`, so the
  first build of README.md, run in `niceemu`, would run through the
  empty words up to it, print its output again and again, and never
  stop, with no message. niceemu now refuses such a program (#178).
  niceasm, the debugger's loader, and the runtime's start-up code all
  take a program at 0, and the debugger loads one there on a board too.
  NiceMonMEGA65's builds pass `--monitor` already.
- **`--memory-bytes` as nicebuild's default** (#168), so that a program
  reserves only the start of its memory. A valid module may access any
  byte below its memory's size, so WASM.md lets the translator reserve
  less only when it is asked to; a program would trap with code 2
  instead. With `auto`, the reserved part ends at `__heap_base`, so the
  heap of `malloc`, `nice.zig`, and `nice.rs` would be empty, and every
  program with one would need a size. The whole page costs some 16,000
  steps of clearing at the start, and no word of the `.bin`, as it is
  `.RES`. Where those steps added up, in the simulations of the cores,
  the kept test programs reserve less already.
- **A smaller C library with 15-digit conversions** (#186), whose
  `printf` and `strtod` would print and read numbers with `DIGITS`,
  `FROMBCD`, and `SCALE10` (DEVICES.md §11.3) in place of musl's
  `fmt_fp` and `floatscan`. Those two take some 7500 words, so it would
  save some 6000, 6.5% of the 92K words a program has on the MEGA65,
  and no program is short of them. It would give up Annex F's exact
  conversions: `%.17g` would no longer read back as the same double,
  and `strtod` would be within 0.875 ulp. It would take a second build
  of the library, an option of nicebuild, the three commands made
  callable from C, and the library's tests run twice. It saves no
  steps on usual values, and Zig and Rust format numbers themselves.
  #192, a jump and a call in one word, would shrink every program
  instead. To revisit when a program runs out of memory on a board.
- **A C compiler that targets NICE directly** (#66), as
  [c-compiler-plan.md](c-compiler-plan.md) planned it: our own front
  end in Python, SSA, `CHAR_BIT` = 32, and the C library compiled
  natively. nicewasm's options have since reached what a simple
  compiler was expected to reach. On `bench.c` at 889c202, by
  `pipecycles.py`, the phases take 2351155 cycles by default, 2045296
  with `--trust-alignment --byte-windows` (13% fewer), and 1839157 with
  `--no-bounds-checks` as well (22% fewer), which a native compiler
  would not check either. The plan's estimate for a simple compiler is
  1.75 to 1.9 million. Only a good compiler would gain, some 10 to 25%
  of the cycles, for a project several times the size of nicewasm, a C
  library ported to `CHAR_BIT` = 32, a second code generator to carry
  through every change of the ISA, and none of the C that reads bytes,
  such as the board's FAT32 and network code. Zig and Rust would not
  gain at all. Code where size or speed matters most, as the board's
  monitor and BASIC, is written in assembly by hand, and #192 gives
  every program 17 to 20% fewer words.
- **A linker, or the C library split into one file per function** (#67),
  so that a program is joined only with the functions it uses. On the
  wasm path, `wasm-ld` already takes only the functions of `libc.a`
  that a program uses. The files joined whole are the hand-written
  runtime: `lib.nasm` (some 224 words), `muldiv_mpu.nasm` (80), and
  `float_fpu.nasm` (298, only if the program calls it), so a split
  would save a few hundred words at most, about 1% of the board's
  monitor. The full split needed #66. A program that prints no floats
  saves 2108 words with `iprintf` in place of `printf` (runtime/README.md).
- **A step counter on the debug link** (#147), so that a host can tell
  that a step ran when both its `k` and its `p` were lost. The cycle
  counter already tells it: it counts every step, and stops at the pause
  (DEBUG.md §6, DEVICES.md §3), so a host reads `CYCLE_LO` before and
  after the step. Neither `mon.py` nor the board's debugger asked for it,
  and `0xFFFFFFD2`–`0xFFFFFFD3` stay free for a later minor.
- **`IDIV` of a nonzero value by 0 as ±∞ with the division-by-zero
  flag** (#198), as `DIV` does. The word operators work on integers, and
  an integer quotient by zero has no infinite value, so it is invalid,
  as every other failure of a word operator is. An infinity can vanish
  in later arithmetic, as 1 / ∞ is 0, where a NaN stays. The parallel
  with `DIV` would break at the edges: 5 `IDIV` −0 would be +∞ where
  5 / −0 is −∞, and 0.7 `IDIV` 0 a NaN where 0.7 / 0 is +∞. `IDIV` and
  `MOD` by 0 would set different flags. No integer division gives an
  infinity: x86, wasm, Java, Python, Rust, and Lua trap or raise an
  error, RISC-V gives −1, and ARM 0.
- **A register that tells the size of the screen** (#203), when the
  screen grew from 25 rows to 28 and a board may show fewer (DEVICES.md
  §8). A program is built for its system, with the runtime's
  `NICE_SCREEN_ROWS` or the system's own number, so it needs no register
  to tell the systems apart. The reserved words among the screen's
  registers have room if one is wanted later.
- **A chunky mode that stays 160×100** (#203), at the top of the taller
  window, with 96 black lines below it. It would be the only place where
  the screen does not fill the display. 160×112 keeps the square blocks
  of 8×8, and its 17920 words fit the 32768 of the MEGA65's screen.
- **28 rows with `-2004`** (#203). That screen is the one of 2004, 25
  rows at `0x400`, and three more would reach into the words
  `0xBD0`–`0xCBF`, which are the program's (DEVICES.md §1.1).
- **A proof of the whole pipelined core for every cycle** (#59), and a
  check of the order of its data accesses against a model of the
  program. The stages are proven one by one, each with assumptions
  about its neighbors that another proof or the core's own assertions
  check (hdl/README.md, The formal checks), and the whole core for the
  first 12 cycles after reset. A proof for every cycle needs invariants
  that tie WRITE's state to every other stage, some fifty to a hundred
  of them, found one trace at a time as the debug link's were: weeks of
  work, and the solver may still not finish. `abc pdr` proved 28
  outputs of the whole core in 10 minutes and timed out. The order of
  the accesses would be a bounded comparison of the two cores on a free
  program, which sees two or three instructions in 8 to 12 cycles. Both
  would mostly check again what the trace diff checks on every run,
  with random stalls, pauses, and holds.
- **SR bits 31, 30, and 23..0 that read 0** (#162), once the interrupts
  no longer used them. They stay as storage, `F1`, `F0`, and `U` (ISA.md
  §1.3). Bits that read 0 would make `?F1` and `?F0` a second "never"
  and `?!F1` and `?!F0` a second "always", a quarter of the condition
  codes, and would put a second mask on every write of R14, side
  effects included, in the emulator, both cores, and the proofs. The
  tests use SR as a pointer and as 32 bits of data. The cost is the
  same: in synthesis the core with the bits as storage came out 77 LUTs
  smaller, inside the noise of ±100, and the other has 20 registers
  fewer.
- **The timer kept as a counter that a program polls** (#162). The
  performance counters already count cycles and microseconds (DEVICES.md
  §3), and a program that waits reads `TIME_LO`.
- **Removing only IRQ, only NMI, or only `WAIT`** (#162). A copy of the
  pipelined core without IRQ, NMI, and `WAIT` saved nothing that could
  be measured. The cost of the interrupts was the saved PC and SR, the
  read of the vector, and the restore by `RTI`, which `INT` alone
  needs. So it was all of the old ISA.md §7 or none of it.
- **The control commands 1 to 3 for the jump and the call of one word**
  (#192), which the interrupts left free. They stay reserved, and `JMP`,
  `JMPR`, and `CALL` are the commands 4, 5, and 6, so that a binary from
  before `V3.0` with `RTI`, `INT`, or `WAIT` halts, where it would
  otherwise jump or call (HISTORY.md, Jumps and calls in one word).
- **One relative jump of one word, in place of `JMP` and `JMPR`**
  (#192). The two differ in the prediction: the pipelined core predicts
  a backward `JMPR` with a condition as taken, and never a `JMP`, and
  nicewasm and `hand.nasm` choose between them on purpose. With one
  jump, predicted whenever it has a condition and goes back,
  `hand.nasm` took 10.0% more cycles, and its heapsort 45.7% more.
- **An assembler that picks the long or the one-word form by the
  distance** (#192). The size of every statement depends only on its
  operand modes and on its constants without a label, which keeps the
  two passes in agreement. So `JMP`,
  `JMPR`, and `CALL` with an address are always one word, a target out
  of reach is an error, and the source says `MOVE PC, label` for one
  (ISA.md §10.1).
- **A distance of 16 bits, or an absolute target, in the one-word
  forms** (#192). The farthest call measured, in CoreMark, is 41611
  words away, beyond the 32768 that 16 bits reach. 21 bits as an
  address would reach the first two million words, where the boards
  have their ROM and RAM, but a distance keeps DECODE's rule for a jump
  back, and the code can be moved.
- **No early redirect for the long forms** (#192), `MOVE PC, label` and
  `ADD PC, PC, offset`, now that the one-word forms have it. It saved
  81 LUTs of the pipelined core, and gained no slack.
- **Four constants in the source encodings that repeat R0** (idea 2 of
  #252): `--R0`, `R0++`, `@--R0`, and `@R0++` as 1, 2, 4, and 8. After
  the quick instructions (ISA.md §5.4) they would save 81 words of
  BASIC's image in NiceMonMEGA65 and 95 of the monitor's, where the
  quick ones save 2464 and 1419. They would end the rule that R0 reads
  as 0 in every mode, and change what encodings do that are defined
  today, where the quick instructions use reserved commands.
- **A short constant in destination mode 011** (#252), which is an alias
  of mode 111: the destination a register, and the field of s1 a signed
  constant of 7 bits, for any operation. It saves about half of what the
  quick instructions save in the ROM's two images, and some two thirds
  in translated code, with 21 LUTs where a prototype of sixteen quick
  commands took 114, and it has no absolute address. It is the fallback that needs no command.
- **Five more quick instructions** (#252): `ADD`, `AND`, `OR`, and `XOR
  Rx, Rx, c` with 17 bits, and `OR Rx, Ry, c`. After the eleven, they
  save 42 words of BASIC's image and 30 of the monitor's.
- **The quick form by the value of a label** (#252). The size of a
  statement would depend on the sizes of the statements before it, so a
  constant with a label keeps its word, 174 words of BASIC's image and
  78 of the monitor's (ISA.md §10.1).
- **The interrupt sweeps in shares, and CI's `hdl` job as a matrix over
  the cores** (#196), to shorten `make -C hdl test`, which the sweeps of
  `hazard.bin` bounded. The sweeps went with the interrupts, and the
  test fell from 13 minutes to 5.
- **One math unit, the math unit of DEVICES.md §2 absorbed into the
  FPU** (#171). The FPU's stack takes two more accesses for each
  operation than the math unit's registers, the write of the command
  and a `DROP`: on the cycle model, with integer commands in the
  emulator's FPU, CoreMark took 5.7% more cycles and Dhrystone 0.8% more,
  with 2 cycles of the FPU for each, and a faster FPU removes neither
  access. A multiply would also wait behind a long command, up to some
  3700 cycles for `TAN` of a huge argument, where the math unit takes 3
  to 33, and a system would need the whole FPU, more LUTs than the
  pipelined core, for a hardware multiply. Moving only the square root
  and the bit counts to the FPU keeps the two 64-bit dividers, the
  largest part of the math unit, and makes the routines of the
  multiplication need the float library.
- **`K` and `PICK` of the FPU's steps in one cycle** (#164), in place of
  two. They are half the steps that a function runs, and the change
  would save some 11% of a function's cycles, from 9% for `ASIN` and
  `HYPOT` to 12% for `SIN`, on typical arguments: some 58 cycles of a
  `SIN` of 500, and 172 of a `POW` of 1630. No benchmark calls a
  function, so none would gain. `K` needs the ROM of the steps to read two steps
  ahead, or the ROM of the constants addressed by the other's output,
  and a taken jump would then lose two steps. `PICK` puts the ROM's
  output, through a subtraction, on the read address of the stack and
  into X, where the FPU's worst paths of several runs end, from the
  command's number and from the ROM of the steps.
- **A busy flag of the sound that a program polls** before each write
  (#209), as on the chip and the Commander X16. The FIFO of 64 writes
  spaces them as the chip's busy time does, one in a sample, and a full
  FIFO holds off the acknowledge, so no program has to poll
  (DEVICES.md §12.3).
- **The chip's two ports for the sound**, one for the number of a
  register and one for its data (#209). They come from the chip's 8-bit
  bus. One word with both has no latch between two writes, so a pause
  or a memory dump cannot split a write.
- **The chip's timers A and B, and the key on of CSM** (#209). They
  would be timers that a program polls, which went with the interrupts
  (#162, above): a program that waits reads `TIME_LO`.
- **A model of the sound written from Yamaha's datasheet alone**, with
  all of the code under the MIT license (#209). The datasheet does not
  hold the chip's bits: the LFO's waves, the detune, and the noise are
  known from ymfm, from Nuked-OPM, and from measurements. Nuked-OPM is
  under the LGPL and jt51 under the GPL version 3, so the model follows
  ymfm, under its BSD 3-Clause license.
- **The sound's RTL in the board's repository**, with only the
  registers here (#209). The samples must be the model's bit for bit,
  so a release here would wait for the board, which CONTRIBUTING.md
  rules out. It is logic with no pins, as the FPU and the math unit
  are.
- **A mixer, or a conversion of the rate, in the sound or its sample
  player** (#209, #216). What is exact is each device's own samples at
  its own rate. The mixer and the rate of an output are the system's,
  and SDL's in the emulator.
- **A second clock for the sound**, such as the 4 MHz of some machines
  with the chip (#209). The device has the one clock of 3579545 Hz, and
  a tune written for another plays at another pitch and tempo
  (DEVICES.md §12.6), which is for the program that plays it.
- **An MP3 decoder in RTL, a soft coprocessor with a decoder, and DMA
  from a ring buffer in RAM** (#216), in place of a FIFO that a program
  fills. A decoder in RTL is a large project, and needs a model in the
  emulator that gives its bits. A coprocessor leaves NICE out of the
  work, and the emulator would have to model it too. DMA needs a port
  of its own into the core's RAM, which costs timing where the margin
  at 100 MHz is small.
- **A device for the synthesis filterbank of MP3** (#217), which would
  take 32 subband samples and put 32 samples into the sample player's
  FIFO. Helix, a fixed-point decoder, translated by nicewasm, decodes
  128 kbit/s stereo at 44.1 kHz in 1.62 M cycles a frame on the
  pipelined core, 62% of the 2.61 M a frame leaves at 100 MHz, as
  nicewasm takes one product of the math unit for a product of two
  extended words (#222). So MP3 needs no accelerator.
- **A FIFO of 2048 samples, a highest rate of 96000 Hz, and rates below
  1000 Hz for the sample player** (#216). 2048 samples are less than two
  frames of an MP3 file, too few for a program that polls. Nothing
  needs 96000 Hz. At 1 Hz, a write to a full FIFO would hold the bus,
  and with it a pause of the debug link, for up to a second, where
  1000 Hz holds it for a millisecond.
- **An underrun of the sample player that plays the last sample
  again** (#216), in place of 0. It clicks as well, and leaves an
  offset.
- **One WAV file with both streams of the sound** (#216), mixed at
  55930 Hz. It would need a conversion of the player's rate, and would
  not be exact, so `--pcm-wav` writes a file of its own.
- **A register between the core and the counters** (seventeenth review
  §5), for `instret_o`, `retire_o`, and the bus events, whose paths
  `make timing` does not see. It can be done with no change to what a
  program reads: the counters take every input a cycle late and return
  their next value. It gains nothing that can be measured. In a build of
  the core with the counters, out of context, the worst path into them
  went from 1.20 to 1.48 ns of slack, inside the range of a placement,
  where the core's own worst had 0.53 ns.
- **`.ALIGN 2` at more places, or at fewer** (#234), than before the
  entries and the loop heads, the rule of ABI.md. On the cycle model,
  over eight programs, the rule takes 0.64% of the cycles in the mean,
  of the 0.98% that even targets would give at no cost:
  - Before every label that a jump, a call, or a table names. Where
    code falls into a label, the padding is a NOP that runs: `bench.c`
    takes 1.87% more cycles on the pipelined core, and the eight
    programs 0.33% more in the mean, for 2.1 to 6.1% more words.
  - Before the entries alone. No NOP runs, but the gain is 0.35%, and
    the padding moves the loop heads inside each function to a parity
    by chance: the raycaster with `RAY_FAST` takes 0.95% more cycles.
  - Before labels chosen one by one from a profile. They give 0.71%, so
    the rule has nearly all of it, with no profile and no list to keep.
  - After a `CALL`, for the return. The padding would run at every
    call, and the returns to an odd address cost 0.0 to 0.6% of the
    cycles.
  - An even start for each joined file. It gains nothing, and the
    `.ALIGN 2` of the entries already keeps a change in one file from
    moving the parity of the next.
  - An option of nicewasm to leave it out, and `.ALIGN 2` in the
    start-up files, whose code runs once.
- **More work in a cycle of the FPU's arithmetic unit** (#164), than a
  shift of any distance, two steps of `DIV`, `SQRT`, and `FMOD`, and a
  product 27 bits at a time. Each of these was built, and its slack is
  the median of `make timing-spread UNIT=fpu`, whose budget is 1.0 ns:
  - The count of the zero bits, the shift to the left, and the exponent
    in one cycle, a cycle less for `ITOF` and the like. It takes 1211
    LUTs more, its median in the `default` flow is 0.613 ns, and none
    of the 7 runs meets the budget. That shift in two stages, by 16
    bits and then within them, takes some 200 LUTs more, for 0.838 ns.
  - The shifter to the right alone. It saves 10 LUTs, and `SIN` gains
    8% where 10%.
  - The second step of `DIV` and `SQRT` after the first in one cycle,
    where the unit forms the second for both results of the first. It
    was the worst path of the FPU in 11 of 14 runs, 9.6 ns in 21 levels
    of logic, and no run met the budget.
  - The whole product of 53 by 53 bits at once, in 9 DSP blocks. `MUL`
    takes 14 cycles from the bus where 15, and the functions 6 to 12%
    fewer where 4 to 9%, for 11 DSPs in all where 8. The medians were
    0.780 and 0.712 ns, and no run of the `timing` flow met the budget.
  - Three products of 18 bits, in the 3 DSP blocks of the product of
    17: `MUL` takes 16 cycles, and the functions 3 to 6% fewer. The 3
    blocks more of the 27 bits cost no slack that the runs show.
  - The product formed early alone, 17 bits at a time: `MUL` takes 17
    cycles where 18, and the functions 1 to 3% fewer.
  - One-hot states for the unit, and DONE from a register that each
    state sets on its way to its last. Neither gained slack in both
    flows.
- **Other ways to a picture of a run in niceemu** (#238), than `--snap
  FILE` at the end of the run and `--frames DIR` for every frame:
  - `--snap STEP:FILE`, a picture at a chosen step. `-n N` already ends
    a run at a step, where `--screen` and `--dump` show it. Several
    pictures of one run are the files of `--frames`.
  - A device register that a program writes for a snapshot. A program
    on a board could not use it, and it would be a device that only the
    emulator has.
  - PPM files. A frame is 3.9 MB of pixels, and some 50 KB as a PNG for
    a screen of text. Zig's standard library has the compressor, so the
    emulator still needs no library.
  - `--frames-every N`, files only for the frames that changed, or a
    pipe to ffmpeg. At the size of a PNG every frame can be written,
    and ffmpeg reads numbers without gaps at a fixed rate.
- **Other forms of the schedule of `niceemu --keys`** (#239):
  - Events at steps, or `F` and `S` before a number for frames and
    steps. A frame is what DEVICES.md §14 tells a program to read the
    keys by, and a schedule in frames keeps its meaning at each rate of
    `--step-rate`.
  - Bytes for the console at a frame. An event sets or clears a bit of
    §14, and the bytes of a run still come from `--input`.
  - Events written into the window's bitmap. The window clears its keys
    when it loses the focus, so the file's keys are a bitmap of their
    own, ORed with the window's at the read.
- **Other ways to give a run in niceemu a board's speed** (#241), than
  `--step-rate N`, a fixed number of steps a second:
  - A model of the cycles in the emulator, which would count the
    pipelined core's cycles of each step, as `bench/pipecycles.py`
    estimates them from a trace. It is the bigger change, and a fixed
    rate is enough for a game to fit its frame.
  - A value for `--step-time` in place of a new option. `--step-time`
    takes no value, so each use of it would change.
  - A window that the rate paces. `--speed` stays apart, and
    `--step-rate N --speed N` runs in real time.
- **Other ways to build routines that a host calls** (#246), than
  `nicebuild.py --entries ADDR`, whose start-up code is a table of
  entries that each start the module at the first call:
  - The name `--usr`. `USR` is a keyword of NiceMonMEGA65's BASIC, and
    nothing here depends on the board.
  - An entry that the host calls first, to start the module. A host
    that forgets the call runs on memory that is not cleared, and
    nothing shows it. The test in each entry costs 3 steps a call.
  - A library module, whose memory is in the image, so that nothing
    needs to start. It takes no floats and no constructors, it does
    not check for the FPU, and its image holds the stack as words
    of 0.
  - A table that the start rewrites into jumps to the functions. It
    would save those 3 steps, and make the code depend on a store into
    itself.
  - A return to the host from `exit`. Each entry would save SP and
    R7 to R12, which a host needs back, at some 15 steps a call.
  - A register that carries the host's putc routine, as R1 does under
    a monitor. The arguments take R1 to R4.
  - A printed table of the entries. `nicebuild.py` prints nothing
    after a build that worked, and entry i is at ADDR + i by rule.
  - A fixed address for data that a host and its routines share. A
    function returns the address of a buffer instead.
- **Other bits and kinds of sprites** (#232), than mirror x and y,
  magnify x and y, and behind, in bits 12..8 of the control word:
  - Sprites of 16×16 pixels of 4 bits, four images to a bitmap. They
    show nothing that a sprite of 32×32 with transparent pixels
    around it does not show.
  - Sprites of 64×64 pixels of 4 bits, four bitmaps to an image. Four
    sprites show the same, and a magnified sprite shows it at half
    the detail. On a board it is as wide as a magnified sprite, so one
    that is magnified too, 128 columns, would break the rule of no
    limit on a row.
  - Sprites of 16×16 pixels of a color each, QNICE-FPGA's second kind.
    A board's line buffers would hold colors of 24 bits, and its pixels
    would pass by the palette. 8 bits a pixel from the palette of the
    bitmap mode, #248, gives more colors on four times the pixels.
  - Two layers of sprites, those behind the foreground and those in
    front, each in the order of the numbers. A board would need a
    second pair of line buffers. The rule of DEVICES.md §13.2, where
    the sprite in front decides, is QNICE-FPGA's.
  - A limit of magnified sprites on a row, in place of a board's wider
    drawing. The emulator would have to count them to show what a
    board shows.
  - A bit of the mode word that tells whether the system has the bits.
    A control word tells it, read back after a write.
- **Other ways to the attributes of the text** (#245), than bit 9 of
  the mode word and the lowest bit of each blue:
  - The 3 bits of a blue made a byte, `b<<5 | b<<2 | b>>1`. A VGA of
    4 bits a channel, as the Nexys4DDR's, cannot show those bytes, and
    each color would leave the rule of DEVICES.md §1.1 that a component
    n is the byte `n × 0x11`. The 4 bits `b<<1 | b>>2` keep the rule.
  - The blue left as it is, its lowest bit both color and attribute.
    White without the underline would show as blue `0xEE`.
  - A word of attributes beside each character, or a second screen of
    them. Each character would take two stores, and a board would
    need more memory.
  - The named colors changed to a blue of `0xE`, so that none has the
    bits. Every program would show its blue `0xEE` where `0xFF`
    without the attributes. The blank of the screen alone changed,
    which shows its foreground only under a cursor.
  - The attributes on the Nexys4DDR. Its mode word reads 0 and takes
    no write, and a word that keeps one bit there would be a new
    register.
- **A write of `RANDOM` that mixes into the generator** (#249). It would
  change what the next read gives, and the word is read-only as the
  counters are (DEVICES.md §15). A program that wants to add what it
  knows hashes it with the word in software.
- **A `rand()` that seeds itself from `RANDOM`** (#249). ISO C wants the
  numbers of `srand(1)` from a program that calls no `srand()`, and the
  tests count on them. A program that wants other numbers on each run
  calls `srand(nice_random())`.
- **A station that keeps out the ARP requests for other addresses**
  (#250), instead of bit 3 of `ETH_CSR`. It needs no bit, but it
  changes what every program of today sees, it does nothing while
  `NET_IP` is 0, as the station then parses nothing, and it leaves the
  other broadcasts.
- **"No broadcasts" decided in the station** (#250), with a port from
  `eth_regs.vhd` to it. The port decides from words 0 and 1 of the
  frame as the station writes them, so the rule is in this repository
  alone, with its test and its proof, and a board gets it with the
  core. A port to the station would go through five files of
  NiceMonMEGA65, and through `sim/eth_sim.vhd`.
- **More slots in the queue of Ethernet frames** (#250), instead of the
  same RAM in chunks:
  - 16 slots of 512 words on every system. They are eight block RAMs,
    and the Nexys4DDR has none to spare: NiceMonMEGA65 uses 134 of its
    135 tiles there, and 277 of 365 on the R6.
  - A number of slots that the system chooses, with a generic, a
    register `ETH_QUEUE` at `0xFFFFFFC5`, and an option `--eth-queue`.
    It gives the Nexys4DDR nothing, costs the R6 6 tiles more for 16
    slots or 14 for 32, and makes the emulator match a board only with
    the right option.
  - The frames that a busy server leaves are small, and a slot holds
    each in 512 words. In chunks, the two block RAMs hold 128 of them.
- **Frames packed by the word** (#250), not from a chunk each. The read
  address would be a sum that takes in the bus's address bits, on the
  path from the bus to the RAM. By the chunk, they are joined on as
  before, and a frame of 60 bytes takes 16 words either way.
- **Room for the longest frame before any frame enters** (#250), as the
  port learns a frame's length only at its end. It is one comparison
  fewer, but holds 105 frames of 60 bytes where the rule "if it fits"
  holds 128, and a program expects that rule.

- **The UART's old latency put back at close** (#243). A tool that is
  killed would leave the low latency mode set anyway, so a user could
  not count on it, and the mode harms no other program. It stays with
  the device until the cable is plugged in again.
- **An option that leaves the UART's latency as it is** (#243). Nothing
  is known to need the 16 ms of an FTDI chip's default, and a port that
  refuses the mode opens as it is.
- **A check of the driver's name before the UART's low latency mode is
  set** (#243), so that only a port of `ftdi_sio` gets it. A user may
  set the flag on any port, and a driver that has no use for it ignores
  or refuses it, so the check would be more code for nothing.

- **Requests in flight on the debug link** (#244), instead of the block
  of the SD card's buffer. A host could send K requests before their
  answers, but a sector would still be the same 2366 bytes, and the
  answers alone, 1627 bytes, take 71 ms at 230400 baud, where the
  block's 4 requests take about 55. `hdl/src/debug_link.vhd` takes no
  byte after the tag of a request that comes before the last answer is
  out, and a UART has no flow control (DEBUG.md §7.1), so the link
  would need a queue of requests, with its proof, and `niceemu --link`,
  the retries of `nicelink.py`, and a board's link over TCP would
  change too. And the 16 reads of `SD_BUF0` have answers that look
  the same, so a host could not tell which one was lost.
- **A signature in the block of the SD card's buffer** (#244), as the
  keys have, instead of `SD_BUFFER`. On a system without the block, its
  addresses reach the RAM, which repeats through the address space, so
  a signature is tested with a write, which changes that RAM under a
  paused program. A read of `0xFFFFFFA7` changes nothing on any system.
- **A block of the SD card's buffer for the link alone** (#244). It
  would show a host other words than the program reads at the same
  addresses. Only the debug registers are there for the link alone
  (DEBUG.md §3), and the block costs a program nothing.
- **A block for the buffers of the Ethernet frames** (#244), as the SD
  card's buffer has. No host tool reads frames through the link. And
  the read address of the queue is a sum of two registers (#250),
  which a block would bring the bus's address into.

- **A debug register for the host's keys** (#240), instead of link writes
  to `0xFFFC0000`–`0xFFFC0007`. The link's registers have no 8 free words
  in a row. A register of events, a key and a down bit, would fit in one,
  but then `hdl/src/debug_link.vhd` would keep 256 bits and need a port
  for them, with its proofs. It would let a host change its keys while
  the program runs, for which there is no use: a host in a closed loop
  is paused when it writes.
- **A new minor of the debug link for the host's keys** (#240). The rule
  is the device's, and a host finds out by reading back what it wrote. A
  minor `0x11` would need a way to say that a system of that version
  takes no keys from the host.
- **The host's keys in place of the keyboard's** (#240), and not ORed
  with them. It would need a mode, and the keyboard would stop working
  while a host is there.
- **A command of nicedbg for the host's keys** (#240). Its `w` does it:
  `w 0xFFFC0002 0x10000` holds Left, and `w 0xFFFC0002 0` releases it.

- **An option of `niceemu --link` that makes a console read not wait**
  (#251), instead of `--input FILE`. The window does that, and so does a
  board. But then the program sees when the host's bytes arrive, and a
  run repeats only while the host keeps ahead of it: a wait of 50 ms
  before the host sent the text changed the whole game of `tennis.bas`.
- **A request that ends the line's input** (#251), so that a host types,
  ends the input, and keeps the connection. It would be a new minor of
  the debug link, for what an option of the emulator does. A board needs
  none, as its console read does not wait.
- **The host's console bytes after the file of `--input`** (#251). After
  the file the read must not wait, so the input has ended, and the host's
  bytes are dropped, as after any end of the input (DEBUG.md §1).
- **The window on SDL's dummy driver** (#251), where a console read does
  not wait, as the way to run such a program under a script. It needs
  the build with the window, which `make window-test` tests apart from
  `make test`.

- **An error of `niceemu --frames DIR` for a DIR that holds frames**
  (#242), instead of their removal. Every run numbers its frames from
  `000000`, so the frames in DIR are those of a run that this one
  replaces, and niceemu replaces every other file that it writes. The
  user would remove them with an `rm -rf` in a Makefile, which removes
  more than the files named as frames. An option that refuses, or that
  keeps the frames, has no use either: a run that must keep the frames
  of another names another DIR.
- **The removal of the older frames at the end of the run** (#242), of
  those past its last frame. A signal or a failed write would leave
  them, and until the end DIR would hold the frames of two runs.
- **A file made in DIR at the start to find out whether it can be
  written** (#242), as `--snap` makes its FILE. It would stay after a run
  of less than a frame, where the files are as many as the frame counter
  reads.

- **Other forms of a sprite of 8 bits a pixel** (#248), than an image in
  bitmaps 2k and 2k + 1 with the colors of the bitmap mode's palette:
  - The 256 words from bitmap b, for any b. They wrap after bitmap 127,
    and need an adder on a board. They save at most one bitmap of 4 bits
    in a mix of both kinds.
  - The leftmost pixel in bits 31..24 of a word, as in a bitmap of 4
    bits. The image would not have the bytes of a frame, and a C program
    would swap the bytes of each word.
  - A window of 256 words in the sprites' own palettes, from
    `0xFFFD1000` + 16n. Two sprites could not share their colors, the
    windows of neighbors overlap, and those of sprites 113 to 127 run
    past the 2048 words.
  - A routine of the runtime that copies the 256 words. Two calls of
    `nice_sprite_bitmap` do it.
- **Collision detection of the sprites in hardware** (#247): a bit a
  sprite that the display sets where the sprite touches another, or the
  foreground of the screen.
  - A program finds them itself at little cost. A trial in NICE
    assembly compared all 8128 pairs of 128 sprites, by position and
    then by a mask of 32 bits a row, in some 100,000 to 150,000 cycles
    by the estimate of `pipecycles.py`, 6 to 9 % of a frame at 100 MHz.
    One sprite against the other 127 takes some 0.1 %.
  - A bit says that a sprite touches something, and not what, so the
    program compares positions anyway. It comes up to a frame late,
    after a fast sprite has moved on.
  - The emulator without the window has no event at a frame, as it
    computes the frame counter from the time at a read. It would have
    to look at the sprites' memory at each frame.
  - A board's line buffers hold only the sprite in front, so it would
    miss a sprite behind another that touches the foreground.
- **`make test` in a tree without git** (#253), such as the source archive
  of a release. All but four of its checks pass there: the layout of the
  `.nasm` files, the round trips of `nicedis`, the references of the
  documents, and the mode of the `.wasm` files. Those guard the
  repository for who changes it, who has a checkout. They would need a
  list of the files with no git, and a run of the whole suite in an
  unpacked archive to keep it right.
- **A stand-in monitor with the file entries of NiceMonMEGA65** (#258),
  `fs_mount` to `fs_delete` and `fs_readname` on the card of `--sd0`,
  for the tests of programs that save and load files.
  - It would be a second FAT32 driver, beside the board's of some 2400
    lines, with long names, paths, folders that grow, and the board's
    error codes, kept in step with a table of a repository that nothing
    here depends on.
  - A program's tests would check the copy, not the monitor that runs
    on the board, and pass where the two differ.
  - The board's ROM runs in niceemu with a card as it is: its own tests
    call the file entries from a program at `0x40000` that way. A
    program's tests run it too (MJoergen/NiceMonMEGA65#252).
- **Other forms of the high-resolution mode** (#259), than 640×512
  pixels of 4 bits, the leftmost pixel of a word in bits 3..0, and
  640×400 with `-2004`:
  - The leftmost pixel in bits 31..28 of a word, as in a sprite's bitmap
    of 4 bits a pixel. The bytes of a word would be in the reverse order
    of the byte windows (DEVICES.md §9), so an array of bytes with two
    pixels a byte would not copy to the screen word by word.
  - No mode with `-2004`. The rule of a write to the mode word would
    depend on an option. The chunky and the bitmap mode reach `0x427F`
    there already, and the rule that the screen of 2004 does not grow
    (#203) is for the text, which shows without a program asking for it.
  - 640×400 pixels with black bars, which fit the 32768 words of the
    MEGA65's screen (MJoergen/NiceMonMEGA65#255). It would be the only
    mode that does not fill the display, which #203 decided against for
    the chunky mode.
  - 640×512 pixels of 2 bits, with 4 colors, or 640×256 pixels of 4
    bits, with 16 colors, each twice as high as it is wide. Both fit the
    20480 words of the bitmap mode, with no new memory on any system,
    and #259 kept them as fallbacks, in case the MEGA65 missed 100 MHz
    with the mode's 8192 new words. Its R3 and R6 meet 100 MHz with the
    mode (#259, in a comment), so neither is needed. 4 colors would not
    help nice_car, a game that redraws the whole picture in every frame,
    which would then stay at 320×256 (MJoergen/NiceMonMEGA65#255, in a
    comment).
- **A split of the screen into two modes at a row** (#261), such as a sky
  in the bitmap mode over a road in the high-resolution mode. The
  palettes of the rows (DEVICES.md §1.13, #266) give its use more: the
  sky has its many colors and keeps its 640 columns, and the picture
  stays in one format, where a split would move with the hills of a game
  in every frame. Bits 31..4 of a row's word are reserved, so a
  mode for each row could still come there.
- **Other forms of the palettes of the rows** (#266), than 16 palettes of
  16 colors and a word a row at `0xFFFD3000`:
  - The table at `0xFFFD2200`. Behind it the palette could grow by 256
    words alone. Now it has room up to `0xFFFD2FFF`.
  - More than 16 palettes. They would be more bits of a row's word, and
    more colors from `0xFFFD2100`, and both have room.
  - A scroll of each row, which changes how a display fetches a row. It
    would have other bits of the row's word.
- **Other forms of the joysticks** (#268), than a word for each of two
  and a signature (DEVICES.md §14):
  - Bits of the keys. Those of a keypad's keys would end "one key, one
    bit", and IDs of their own would give a meaning of ours to IDs that
    are HID's, and a program could not find out whether a system has
    them.
  - Keys for them in the emulator's window. They also type and set their
    own bits. A program that takes joysticks takes keys too, and a test
    has `--keys` and the debug link.
  - A debounce asked of a system. A program that reads once a frame does
    not need it.
  - Paddles. They are analog, and would be words of their own, which the
    block has room for.
