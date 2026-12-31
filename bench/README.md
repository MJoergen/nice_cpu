# bench

A benchmark for code that reaches NICE through wasm: `bench.c`, compiled
with clang and the small C library, translated by `nicewasm`, and run on
the emulator or on the core. Next to it is `hand.nasm`, the same
benchmark written in NICE assembly by hand, which shows how far the
translated code is from what the machine can do. `simple.nasm` is
`hand.nasm` with two phases written as a simple C compiler would emit
them (see A simple compiler below). They are for measuring
the translator's output and the core, phase by phase, not for comparing
NICE with other processors.

    make            # run the three, and float.c, on the emulator and print their tables
    make dhry       # run Dhrystone 2.1 on the emulator
    make test       # the same, and check every result
    make core       # run both on the pipelined core in GHDL (about 21 minutes)
    make core CORE=multicycle  # the same on the multi-cycle core (about 57 minutes)
    make core SIM=nvc          # the same in nvc (4 minutes, and 6 on the multi-cycle core)
    make core-dhry  # run Dhrystone on a core in GHDL, CORE as above, and check it (about 2.5 minutes, 139 seconds on the pipelined core and 164 on the multi-cycle one; 29 and 38 in nvc)
    make coremark   # run CoreMark on the emulator with both sets of seeds
    make core-coremark         # run CoreMark on a core, CORE and SIM as above, and check it (14 minutes on the pipelined core in GHDL; 80 seconds in nvc, 118 on the multi-cycle core)
    make ray        # run the raycaster on the emulator, as translated and with RAY_FAST
    make ray-window # the raycaster in niceemu --window, on and on (make -C ../emulator window first)
    make core-ray   # run the raycaster on a core, CORE and SIM as above, RAY=ray or rayfast, and check it
    make hazards    # count the pipeline hazards of MICROARCH.md §5 in both
    make cycles     # estimate the cycles of the three on the pipelined core of MICROARCH.md
    make profile    # the same, charged to the source lines, in build/*.cyc.txt
    make compare    # the model's cycles beside the pipelined core's, phase by phase and by cause, with the difference in percent, after make core
    make words      # the size in words of the benchmark, safe.zig, CoreMark, the float library, and math modules, and of the C library's parts (needs clang)
    make mathsteps  # the steps of a call of each math function of the C library on the emulator (needs clang)
    make native     # build and run bench.c, float.c, CoreMark, and the raycaster on the host, as a check
    make wasm       # rebuild bench.wasm, float.wasm, dhrystone/dhry.wasm, coremark/coremark.wasm, and ray.wasm (needs clang)

`dhrystone/` is Dhrystone 2.1, the classic benchmark for comparing
small processors, ported to the C library (see Dhrystone below), and
`coremark/` is CoreMark, its successor, ported the same way (see CoreMark
below). `ray.c` is a raycaster on the bitmap mode of the screen, which
measures the frames a second (see The raycaster below).
`float.c` is a benchmark of floating-point code, and so of the float
library (see The float benchmark below). `libc/` holds the programs that
measure the sizes and steps of the C library's parts that
runtime/README.md quotes (see The size of a module below).

The programs that use floats, `float.c`, Dhrystone, and CoreMark, are
joined with the float library, `runtime/float_fpu.nasm`, which uses the
FPU, and go to `build/`. `make core`, `core-dhry`, and `core-coremark`
run them with the FPU, `hdl/src/fpu.vhd`.

`bench.wasm`, `float.wasm`, `dhrystone/dhry.wasm`,
`coremark/coremark.wasm`, and `ray.wasm` are checked in, so `make` and
`make test` need only Python 3 and the emulator, as the translator's
tests do. `make wasm` needs clang with the wasm32 target and wasm-ld, and
it builds `runtime/libc/libc.a` first.

## The phases

Each phase is a well-known kernel with a known result, and each one
isolates a few of the costs that translated code pays.

| Phase | What it does | What it exercises |
|---|---|---|
| `rng64` | xorshift64* fills a 4096-byte buffer and 1024 integers. | `i64` multiplication and shifts, byte stores, word stores. |
| `crc32` | A table-driven CRC-32 of the buffer, with the table built first. | Byte loads, word loads with a computed index, shifts, xor. |
| `bst` | The integers go into a binary search tree of static nodes, which a recursive walk hashes. | Loads and stores of struct fields at constant offsets, calls. |
| `heapsort` | Sorts the integers in place. | Word loads and stores with computed indices, signed comparisons, swaps. |
| `vm` | A bytecode interpreter with ten opcodes runs a loop of 2000 iterations. | A `switch`, which is a `br_table` in wasm, byte fetches, a word stack. |
| `strings` | 64 strings made from the buffer are sorted with `strcmp`, joined with `strcpy`, and searched with `strstr`. | Byte accesses through the C library. |

There is no float phase, because it would measure the float library
rather than the translator. `float.c` does that. There are no function pointers and no
`malloc`.

The sizes are the defines at the top of `bench.c`. All of the data is
static, so the program needs one page of linear memory. The phases run
in this order on purpose: `bst` takes the integers in the order `rng64`
left them, and `heapsort` sorts them afterwards.

## The output

Each program prints one line per phase: the instructions and the cycles
of the phase, from the performance counters of DEVICES.md §3, then the
phase's result and whether it is the expected one. `main` returns the
number of phases with a wrong result, so R1 is 0 after a good run.

These are the tables from the emulator. First `bench.c`
through nicewasm:

    phase      instructions       cycles  result
    rng64            51745        51771  0e18cd0a  ok
    crc32            63513        63539  2df3b109  ok
    bst             297821       297847  55a72225  ok
    heapsort        298907       298933  bdb22882  ok
    vm              840047       840073  04156880  ok
    strings         100337       100363  d9867cf6  ok
    total          1652370      1652526

Then `hand.nasm`:

    phase      instructions       cycles  result
    rng64            39950        39954  0e18cd0a  ok
    crc32            27658        27662  2df3b109  ok
    bst             114178       114182  55a72225  ok
    heapsort        175656       175660  bdb22882  ok
    vm              112013       112017  04156880  ok
    strings          21393        21397  d9867cf6  ok
    total           490848       490872

The instruction count leaves out the reads of the counters, and the
cycle count includes them. The emulator counts one cycle per
instruction, so its two columns differ only by those reads. On the core
the cycles are clock cycles, and `make core` shows how many each
instruction takes. The start-up code, which sets the linear memory to 0
for the translated program, and the printing are outside the phases.

## The hand-written version

`hand.nasm` keeps to these rules, so that the two programs measure the
same work:

- The same phases, sizes, algorithms, and results as `bench.c`, and the
  same table. The optimization is at the instruction level: operands in
  memory, conditional instructions instead of jumps, flags from the
  operation itself, side effects on pointers, tail calls, and the math
  unit used directly, with an operand left in place where it does not
  change. The interpreter dispatches through a jump table, as the
  translated `switch` does, not through addresses in the program. A
  conditional jump back that is mostly taken, such as a loop's back
  edge, is `JMPR label`, the one-word jump of
  [ISA.md](../doc/ISA.md) §5.3 that DECODE predicts taken
  ([MICROARCH.md](../doc/MICROARCH.md) §5.4).
- The entries of its routines and the heads of its loops are at even
  addresses, with `.ALIGN 2` before their labels by the rule of
  [ABI.md](../runtime/ABI.md), as nicewasm puts it in the translated
  code, so that neither program gains or loses by the parity of a
  jump's target. The padding before a loop head runs once at each entry
  into the loop. `make test` checks the rule in `hand.nasm` and
  `simple.nasm`, with `runtime/test/alignrule.py`.
- The data layout is the natural one for a word-addressed machine. The
  byte buffer stays packed, four bytes to a word, as in linear memory.
  The strings have one character per word, as a C `char` does in ABI.md, the interpreter's program has one word per opcode or operand, and
  pointers are word addresses. The tree's nodes are four words, as in the
  wasm version.
- The C library routines of the strings phase are written inline.

The ratio of the instruction counts, translated to hand-written:

| Phase | Ratio | Where the translated code loses |
|---|---|---|
| `rng64` | 1.3 | `i64` shifts take the same two-word steps either way, and the 64-bit product three products of the math unit. |
| `crc32` | 2.3 | A byte load is seven instructions with its own bounds check, against a word read with a side effect on the pointer and shifts by hand. The table lookups need no check. |
| `bst` | 2.6 | Each node's fields take a compare and a skipped jump before their reads, which the hand-written code does without. |
| `heapsort` | 1.7 | The array elements take a compare and a skipped jump before their reads and writes, and the signed comparisons take two instructions either way. |
| `vm` | 7.5 | The `br_table` checks its index, each stack cell is a checked word access, and the bytecode fetch is a byte load of seven instructions, where the hand-written interpreter has one word per opcode and the operands in registers. |
| `strings` | 4.7 | Every character is a byte load of seven instructions, where the hand-written strings have one character per word. |
| total | 3.4 | |

Issue [#73](https://github.com/MJoergen/nice_cpu/issues/73) listed the
ways to close the rest of the gap, and each is done, decided against
(doc/review/decisions.md), or out of scope.
A byte load of linear memory stays several instructions, since the
memory is byte-addressed and packed four to a word (WASM.md).

On the multi-cycle core, which takes about ten cycles for a plain
instruction, the two programs run like this, with the quick
instructions of [ISA.md](../doc/ISA.md) §5.4 (#252):

| Program | Instructions | Cycles | Cycles per instruction | GHDL time |
|---|---|---|---|---|
| `bench.c` through nicewasm | 1652370 | 15732252 | 9.5 | 57 minutes for both, on an idle machine |
| `hand.nasm` | 490848 | 5106972 | 10.4 | |

So the hand-written program is 3.4 times shorter in instructions and 3.1
times faster in cycles. In the translated program, `rng64` has the most
cycles per instruction, 10.5, and `vm` in the hand-written one, 12.8.

`make core` runs them on the pipelined core (the default), on the same
programs as the multi-cycle core above:

| Program | Instructions | Cycles | Cycles per instruction | Faster than the multi-cycle core |
|---|---|---|---|---|
| `bench.c` through nicewasm | 1652370 | 2310356 | 1.40 | 6.8 times |
| `hand.nasm` | 490848 | 1240241 | 2.53 | 4.1 times |

Both programs close their loops with `JMPR`, a backward conditional
jump that DECODE predicts taken ([MICROARCH.md](../doc/MICROARCH.md)
§5.4, translator/README.md).

On the pipelined core, `make core` also prints how long data reads waited
for their condition or for an older micro-operation, the waits that
speculative reads would remove ([hdl/README.md](../hdl/README.md), The
pipelined core). The cycles count from reset, so they include the start-up
and the output:

    bench: Read waits: 2392359 cycles; went on: 80 for the condition, 0 for an older micro-operation; dropped: 0, 4
    hand:  Read waits: 1247672 cycles; went on: 269 for the condition, 0 for an older micro-operation; dropped: 0, 48002

So such waits cost 0.003% and 0.02% of the cycles (MICROARCH.md §5.3).


The hand-written program gains less, because more of its time goes to
what a pipeline cannot hide: `vm` jumps through a table every three or
four instructions, which flushes the pipeline, and `strings` and `bst`
read the math unit right after writing its operands
([hdl/README.md](../hdl/README.md), The pipelined core).

## A simple compiler

`simple.nasm` estimates what a C compiler that targets NICE directly
would gain over nicewasm ([doc/review/c-compiler-plan.md](../doc/review/c-compiler-plan.md)).
It is `hand.nasm` with the `vm` and `strings` phases written the way a
simple compiler would emit them from `bench.c` with `CHAR_BIT` = 32
([ABI.md](../runtime/ABI.md)): locals in registers, local arrays in the
frame, loads folded into the one instruction that uses them, the math
unit inline, and the C library routines of `strings` as separate
functions, called by the ABI. It uses no `@R++` or `--R`, no conditional
instruction but a jump, and no flags from an earlier operation, and each
case of the `switch` jumps back to the top of the loop. A loop tested at
the bottom closes with `JMPR label`, as in `hand.nasm`. Before the
strings phase, outside its timing, the byte buffer is unpacked to one
byte per word, as `unsigned char buf[]` is with `CHAR_BIT` = 32. The
other four phases are those of `hand.nasm`.

The two phases, in instructions on the emulator and in cycles by
`make cycles`, with the quick instructions (#252):

| Phase | nicewasm | `simple.nasm` | `hand.nasm` |
|---|---|---|---|
| `vm`, instructions | 840047 | 314016 | 112013 |
| `vm`, cycles | 1224107 | 742066 | 602049 |
| `strings`, instructions | 100337 | 45793 | 21393 |
| `strings`, cycles | 158501 | 106455 | 47830 |

So such a compiler would take 1.65 times fewer cycles than nicewasm in
`vm` and 1.49 times fewer in `strings`, about three quarters and half of
what `hand.nasm` saves. `make test` checks its results as it checks the
others'. `make core` does not run it.

Such a compiler was decided against (#66,
[doc/review/decisions.md](../doc/review/decisions.md)). nicewasm with
`--trust-alignment --byte-windows --no-bounds-checks` takes 1665374
cycles in the six phases of `bench.c`, by `pipecycles.py`,
which is 5% below the plan's estimate of 1.75 to 1.9 million for a whole
simple compiler. `simple.nasm` itself takes fewer, 1438804, as its other
four phases are those of `hand.nasm`.

## The hazard profile

`hazards.py` counts how often the pipeline hazards of
[MICROARCH.md §5](../doc/MICROARCH.md) occur in a program, from the
emulator's trace, and `make hazards` runs it on both programs. It takes
`.bin` files, which it runs on the emulator with `--trace`, or traces that
`niceemu --trace` wrote. The emulator is the one in `emulator/zig-out/bin`,
or `$NICEEMU`.

Each instruction is decoded into the registers it reads and writes, its
data accesses, its constant words, and its micro-operations, and compared
with the one, two, and three instructions before it. A skipped instruction
counts as if it ran, because DECODE sees its operands before the condition
is known. For each program the output gives the number of instructions,
the distributions of the instruction length in words and of the
micro-operations, and then one line per hazard with its count and its
share of all instructions. This is the output for `hand.nasm`:

    hand: 493468 instructions, 90569 skipped (18.4%)
      words        1: 66.4%  2: 32.3%  3: 1.3%  4: 0.0%   mean 1.35
      micro-ops    1: 85.7%  2: 14.1%  3: 0.2%   mean 1.14
      conditional                                                   136011  27.6%
      ...
      reads a register the previous instruction writes              149021  30.2%
      ...
      registers read from the previous instruction: R2 8.6%, R1 7.0%, ...

The last lines count what costs a cycle on the core which forms every operand value, address, and shift count in PREPARE: the shifts by the kind of their count (a
constant, R0 and R15 included, a register, memory, or an adder, `c[R]`
or `--R`, which WRITE reduces in a cycle of its own whoever wrote R), the shifts whose
count register the previous instruction writes, the sources in mode 001
or 011 and the store addresses in mode 011, 101, or 111 whose register
the previous instruction writes, the same for stores through `@R` or
`@R++`, the taken jumps that WRITE resolves, by their target (a
constant, a word in memory, or computed), and the register destinations
in mode 001 or 010. A jump that DECODE resolves is a one-word `JMP`,
`JMPR`, or `CALL`, `MOVE R15, c`, or `ADD R15, R15, c`, with the
condition "always", or one that DECODE predicts taken, as in the core
(MICROARCH.md §5.4): a one-word `JMPR` with another condition that goes
back, or the `ADD` with another condition and `c` negative. A trace
shows no constant words, so the predicted `ADD` counts only when FILE
is a `.bin`. The `JMPR` has its distance in its own word, and counts
from a trace too. A `MOVE`
to R15 of a register or a sum is resolved in WRITE, in one cycle, and
any other operation on R15 computes its target. In both programs, no
shift's count register and no source in mode 001 or 011 came from the
previous instruction, and there were no computed jumps and no
destinations in mode 001 or 010, and no shift whose count WRITE
reduces. `hand.nasm` has six jumps to a register.

MICROARCH.md §5.6 has a table of these shares and the decisions it led to. `hazards.py --test` checks the counts on a small program whose hazards
are counted by hand in the script, and `make test` runs it. `make
typecheck` runs mypy on `expected.py`, `hazards.py`, and the tools below.

## The cycle estimate

`pipecycles.py` estimates the clock cycles a program takes on the
pipelined core of [MICROARCH.md](../doc/MICROARCH.md), and `make cycles`
runs it on both programs. Like `hazards.py`, it
takes `.bin` files, which it runs on the emulator with `--trace`, or
traces. It is a model built from MICROARCH.md, not the core. Each
instruction of the trace is decoded as `hazards.py` decodes it, split
into its micro-operations, and sent through the stages of the pipelined
core, FETCH, DECODE, SEQUENCER, PREPARE, and WRITE
([MICROARCH.md §3](../doc/MICROARCH.md#3-pipeline)), under these rules of
MICROARCH.md §3 to §5:

- two words fetched per cycle;
- a bubble of 3 cycles for a jump that DECODE resolves, 2 behind a read,
  which holds the stream up a cycle, and of 7 for one resolved in WRITE;
- DECODE's skid register, which holds a micro-operation that PREPARE does
  not take;
- a data read that waits for an older write of SR, or for an address
  register written by the previous micro-operation;
- one data access per cycle on the bus, and a read that is on the bus a
  cycle after PREPARE loads it;
- a store that retires as it leaves WRITE for DBUS's store register, is
  on the bus from there a cycle later, and that FETCH waits for;
- a store behind it, which leaves WRITE in the cycle the bus takes the
  store before, or later;
- a cycle more for an access to another slave of the bus than the one
  before;
- read data that reaches WRITE a cycle after its ACK, unless it only goes
  into a register;
- the math unit of `hdl/src/mpu.vhd`: a product two cycles after the
  write of an operand, and a quotient after one cycle per bit, less the
  runs of eight zero bits that the divider skips, which the model works
  out from the operands in the trace;
- the FPU of DEVICES.md §11, `hdl/src/fpu.vhd`, by averages: a command
  keeps it busy for a cycle if it is a stack command, `--fpu-long`
  cycles (42) for `DIV`, `SQRT`, `ISQRT`, `FMOD`, `SCALE10`, and
  `DIGITS`, and `--fpu-op` cycles (11) for the others. The FPU takes
  each access into a register and serves it in the next cycle at the
  earliest, with its ACK in the cycle after; every access but a read of
  `CMD` is served once the command ends. One access more is taken while
  one waits, and the rest wait on the bus, as do accesses to other
  devices, which the bus decoder holds until the FPU's ACKs are in. The
  FPU's times depend on the operands, and the model leaves out the
  pushes through `X_W`, the reads of `X_W`, and the accesses of `X_S`
  for a value that does not convert by moving its bits, which go through
  its unit too. The averages give `float.c` on the pipelined core within
  1% and `float_inline` within 6%, which `make compare` shows after the
  top-level `make slow`. `pipecycles.py --test` checks the times by
  default on a command of each kind, and that the defaults of its
  `Model`, which `cycprof.py` uses, are those of the options. `make
  test` checks that `float_inline` runs fewer instructions than `float`.

Every cycle above one per instruction is
charged to the rule that caused it, so the output says where the time
goes, and a program that reads the instruction counter around each phase,
as both programs do, gets a row per phase:

    bench.bin: 1695764 instructions, 2392254 cycles (estimate), CPI 1.411
      cycles above 1/instruction: 696490
      ...
      taken jumps resolved in WRITE (flush)                        270193  0.159/instr  38.8%
      jumps DECODE resolves (early-redirect bubble)                 77991  0.046/instr  11.2%
      ...
      read data a cycle after the bus (registered request)         103501  0.061/instr  14.9%
      read data used by more than a register write                 180100  0.106/instr  25.9%

      phase         instr    cycles    CPI   main extra cycles per instruction
      rng64         51745     78418  1.515   mpu 0.35, bus 0.09, early 0.07, readlate 0.01
      ...
      total       1652370   2310030  1.398

`NICEWASM` gives nicewasm other options, and `BUILD` another directory,
so that the files of `make test` stay as they are:

    make cycles BUILD=build/fast NICEWASM="python3 ../translator/nicewasm.py --trust-alignment --byte-windows"

The six phases of `bench.c` then take 2009186 cycles, 13% fewer, and
1665374, 28% fewer, with `--no-bounds-checks` too, which
[translator/README.md](../translator/README.md) quotes.

The bubbles are the core's. A jump that WRITE resolves leaves WRITE in
cycle c − 2 and flushes in the same cycle, and the redirect reaches
FETCH from a register in c − 1 (MICROARCH.md §5.4). FETCH issues the
request in c, so it is on the bus in c + 1, and the memory acknowledges
in c + 2. DECODE takes the instruction in c + 3 and emits its micro-op
in c + 4, PREPARE passes it on in c + 5, and WRITE runs it in c + 6: 7
cycles. A jump that DECODE resolves redirects FETCH in the cycle DECODE
takes it, d, so the target is in DECODE in d + 4, 3 cycles later than
the instruction after the jump would have been, and a cycle more right
after a store, which FETCH waits for. A jump that DECODE predicted taken
and that is skipped costs a flush, like a taken jump that WRITE
resolves. `hdl/test/bubble.nasm` measures 7
and 2, since its read of the cycle counter before the jump holds the
stream up a cycle, which hides one cycle of the early bubble but none of
the flush. Each case of `pipecycles.py --test` gives the core's cycles,
step by step, with `--retires` below.

The phases of the translated program take an estimated
2310030 cycles, 1.40 per instruction, and those of `hand.nasm` 1240162,
2.53 per instruction: the hand-written code has more instructions with
side effects, memory operands, and reads of the math unit, and fewer
instructions in all. Options such as `--flush`, `--early`, `--agen`,
`--read-bus`, `--slave-gap`, `--mul`, `--div-skip`, `--fpu-op`, and `--fpu-long` set the model's parameters, to try a design
change before it is built. Four options, each 1 by default, are the rules of the core, which forms every operand value, address, and shift count in PREPARE (MICROARCH.md §7.3 and §7.4); 0 turns a rule off: `--shift-late N`
gives a shift whose count WRITE reduces N cycles more in WRITE, and a
rotation through C 2N: a count from memory, through an adder (`c[R]` or
`--R`), with a side effect, in R14, or of `C<C` or `C>C`, but for a
constant word (MICROARCH.md §7.3);
`--shift-reg N` makes a shift wait N cycles in PREPARE for any other
count register that the previous micro-op writes, as `--agen` does for
an address register; `--sum-wait N` does the same for a source in mode 001
or 011, and a store address in mode 011, 101, or 111, the sums that
PREPARE forms; and `--dest-adjust N` gives a register destination in
mode 001 or 010, and a jump to a computed target, N cycles more in
WRITE. A store through `@R` or `@R++` never waits, since WRITE takes
the value it wrote last. With the four rules, the translated program's
phases take 2310030 cycles, against 2308317 without, and those of
`hand.nasm` 1240162 against 1239138. A fifth, `--read-late N`, also 1 by
default, has WRITE take read data N cycles after its ACK, but for a
micro-op whose data only goes into a register: s0 or s1 with a side
effect, and a `MOVE` into a register other than R15 (MICROARCH.md §5.3).
Without it, the phases take 2220042 cycles and 1160688. `pipecycles.py --test` checks the model on
small programs whose cycles are worked out by hand in the script, and
`make test` runs it, and then the model on both programs with `--phases
6`, which fails unless each reads the instruction counter around its six
phases.

`make compare` prints the model's cycles beside the pipelined core's,
phase by phase, with the difference in percent, from the output of `make
core`, which must have run first, on the same `.bin`: for `bench` and
`hand`, and for `float` and `float_inline` when `make core` has run them,
as the top-level `make slow` does. With the quick instructions (#252):

| Phase | `bench.c`, model | Core | Model − core | `hand.nasm`, model | Core | Model − core |
|---|---|---|---|---|---|---|
| `rng64` | 78418 | 78472 | −54 | 61490 | 61503 | −13 |
| `crc32` | 80706 | 80760 | −54 | 39977 | 39990 | −13 |
| `bst` | 399246 | 399301 | −55 | 225134 | 225147 | −13 |
| `heapsort` | 369052 | 369107 | −55 | 263682 | 263695 | −13 |
| `vm` | 1224107 | 1224161 | −54 | 602049 | 602063 | −14 |
| `strings` | 158501 | 158555 | −54 | 47830 | 47843 | −13 |
| total | 2310030 | 2310356 | −326 | 1240162 | 1240241 | −79 |

The difference is all but the same in every phase of a program, so it
lies at the reads of the instruction counter around the phases, whose
timing the model does not follow exactly, and not in the phases.

`make compare` also sets the model's cycles beside the core's by cause,
phase by phase, with `pipecycles.py --causes`, from the retire log of
`make core` below, which gives the cause of each of the core's cycles
(MICROARCH.md §8.1). The model charges a cycle to what bound a micro-op,
the core to what WRITE did in it, so they compare in groups:

| Group | The model's causes | The core's causes |
|---|---|---|
| retire | one per instruction, multi-micro-op | RETIRE |
| refill | pipeline start, flush | REFILL |
| bubble | early | BUBBLE |
| fetch | fetch | FETCH |
| register | agen, shiftreg, sumwait | REG |
| order | sr, jump | ORDER |
| bus | bus | BUS, STORE |
| read | readbus, readlate, mpu, fpu | STALL, READ, LATE |
| shift | shiftlate | SHIFT |
| adjust | adjust | ADJUST |
| other | | OTHER |

Both counts give the same cycles in each phase, but for one cycle: the
core counts a bubble more in each phase of the translated program, and a
read more in `vm` of `hand.nasm`. They give the same in every group but
one pair, where each counts a cycle in the other's group. The model's fetch cycles after a redirect, where the
target is not yet fetched, are the core's refill or bubble, which last
until the target reaches WRITE: 6 of the translated program's 10
and 4 of `hand.nasm`'s 8. Every other group of the
translated program but the bubble agrees to the cycle. In `hand.nasm`, the model counts
as bus what the core counts as read: a cycle in each phase, and beyond
that a cycle in each of the 1024 rounds of `bst` and the 2000 of `vm`
where a read of memory follows a store to the math unit. The bus decoder
holds such a read for a cycle, which the model charges to the bus, and
the core to the read, which is on the bus by then.

`make core` also has the testbench write a retire log,
`hdl/build/bench_pipeline.retires` and `hand_pipeline.retires`
(`G_RETIRE_LOG` of `hdl/test/tb_core.vhd`): a line per step, with the
cycle it retired in and its address. `pipecycles.py --retires FILE`
compares the model with it, step by step. For each step it takes the
core's cycles since the step before, less the model's, and sums them by
the cause the model charged the step and by address, so the rules the
model lacks show up as causes and addresses with large sums. The runs
part where the program prints the cycles it measured, since the core's
differ from the emulator's, and the comparison stops there:

    python3 pipecycles.py --retires ../hdl/build/hand_pipeline.retires build/hand.bin

The model is 30 cycles below the core over the first 1587854 steps of
the translated program, which take the core 2216625 cycles, and 34
above it over the 493408 steps of `hand.nasm`, which take 1247463: 64
above at `pu.loop` in `print_u64`, and 28 below at the read of the
remainder after it.

`cycprof.py` charges the model's cycles to the source lines of a program,
and `make profile` writes `build/bench.cyc.txt`, `build/hand.cyc.txt`,
and `build/float.cyc.txt`.
It takes the assembly of the whole program and the `.bin` assembled from
it, runs the model as `pipecycles.py` does, and writes the source with
two columns in front of each line, how often its instruction ran and the
cycles it cost above one per run, and the causes after the line. The
cycles land on the instruction in whose WRITE the model saw them wait: a
taken jump's on the instruction at its target, and a math unit wait's on
the read of the result. In heapsort's inner loop, for example:

        7722   20100         ADD     R7, R1, 2                  early20100
        7722                 CMP     R7, R8
        7722                 ?V XOR  R14, R14, 0x10000000

A `CALL` of a label is one instruction. A `CALL` of a register or of
memory is two, and its run count is that of one of them.
`cycprof.py --test` checks the charging on a counted loop whose cycles
are worked out by hand in the script, and the runs of both kinds of
`CALL`, and `make test` runs it.

## The size of a module

`words.py` gives the size in words of a wasm module translated by
nicewasm, the measure that [translator/README.md](../translator/README.md)
quotes for `test/safe.zig`. `make words` prints it for `bench.wasm`,
`translator/test/safe.wasm`, and `coremark/coremark.wasm`: 7881, 4237,
and 20353 words. `words.py --options` gives nicewasm options of its
own, and `make words` prints the benchmark with
`--trust-alignment --byte-windows` too, 6469 words, 18% fewer, and with
`--no-bounds-checks` as well, 4443, 44% fewer. 2108 of the benchmark's
words are the
float conversions of `printf`, which every program that calls it gets,
and `iprintf` leaves out (runtime/README.md). A `.nasm` file is counted
as it is, and `make words` prints the size of the float library,
`runtime/float_fpu.nasm`, 298 words. It also builds `build/math.wasm`, with
clang, a module of the math functions of the C library that are C, in
double and float, and prints its size, 800 words, which
runtime/README.md quotes. The others are routines of the float library.
Then it prints the sizes of the programs of `libc/` that call `printf`,
`iprintf`, `sscanf`, and `siscanf` with `%d` alone, built with
`nicebuild.py`, and the words that each of those math functions brings
into a program, in double and float: with `words.py --minus`, the words
of a module of `libc/mathbase.c` with the function exported too, less
those of the module of `libc/mathbase.c` alone. `mathbase.c` uses the
float library, so the module has the check for the FPU already
(translator/WASM.md), which every program that uses a float has.
runtime/README.md quotes all of these. `make mathsteps` runs
`libc/mathsteps.c` on the emulator, which prints the steps of a call of
each math function that runtime/README.md quotes, and says how it
counts them. Each module is translated and
assembled on its own, with the labels it uses but does not define, such
as the runtime's routines, defined as 0 first; niceasm never writes a
quick instruction for a constant with a label in it, whatever its value
(ISA.md §10.1), so that changes no size. The count
is the words the assembler emits, instructions and data, with the words
of 0 of `.BLK` and the padding of `.ALIGN`, and not the words that
`.RES` reserves for the linear memory. `words.py --test`
checks the count on a snippet whose words are counted by hand in the
script, and `make test` runs it.

## Checking the results

The expected results are computed three ways. `expected.py` computes
each phase in Python from the sizes in `bench.c`, written again from the
phase's description rather than copied from the C. `make native` runs
the same C on the host. And `make test` runs the translated program and
the hand-written one on NICE. All must agree, and `make test` checks
that the `EXPECT` defines in `bench.c` and the `EXPECT` equates in
`hand.nasm` are the values of `expected.py`.

To change a size, edit its define in `bench.c` and its equate in
`hand.nasm`, run `python3 expected.py` and put its values in both files,
then `make wasm`. A smaller `VM_LOOPS` or `ARR_WORDS` is the quickest way
to a shorter run on the core.

## The float benchmark

`float.c` measures floating-point code, which the float library does,
as nicewasm turns each float instruction of wasm into a call to it
(WASM.md), `runtime/float_fpu.nasm`, with the FPU. It keeps to the rules
of `bench.c`: phases with known results, timed with the counters, and
the same table. It is a program of its own, not more phases of
`bench.c`, so that the figures of `bench.c` stay comparable across
releases, and so that `hand.nasm` needs no float library written by
hand.

| Phase | What it does | What it exercises |
|---|---|---|
| `convert` | 128 xorshift32 values go to f32 and f64, are multiplied by 0.75 or divided by 3, and go back to integers. They fill an f32 and an f64 array, scaled to [-1, 1]. | Conversions between integers and floats and between f32 and f64, and an f64 divide. |
| `dot32` | The dot product of the f32 array with itself reversed. | f32 multiply and add. |
| `dot64` | The same with the f64 array. | f64 multiply and add. |
| `mandel` | Up to 16 iterations of the Mandelbrot set at each point of a 12 by 8 grid, in f32. | f32 multiply, add, subtract, and compare. |
| `norm` | Normalizes 40 vectors of three f32 components from the array. | f32 square root and divide. |

A result is the bits of a float, or an FNV-1a hash of them, or of the
iteration counts in `mandel`, so that the check is exact and the
program needs no float conversions. `floatexpected.py` computes each phase in
Python from the sizes in `float.c`. Python's floats are f64, and it
rounds the result of each f32 operation to f32 with `struct`, which
gives the correctly rounded f32 result for +, −, ×, ÷, and the square
root. `make test` checks that the `EXPECT` defines in `float.c` are its
values, and runs the program; `make native` runs it on the host. To
change a size, edit its define, run `python3 floatexpected.py`, put its
values in `float.c`, and run `make wasm`.

The program is 7236 words, the float library among them. The table
from the emulator:

    phase      instructions       cycles  result
    convert          40744        40770  97943df8  ok
    dot32             4687         4713  c0c723f7  ok
    dot64             6310         6336  ba3319ea  ok
    mandel          106736       106762  4c25faf9  ok
    norm             11077        11103  7703cd00  ok
    total           169554       169684

On the pipelined core, `make core CORE_PROGRAMS=float` gives:

    phase      instructions       cycles  result
    convert          40744       100670  97943df8  ok
    dot32             4687        13222  c0c723f7  ok
    dot64             6310        14859  ba3319ea  ok
    mandel          106736       337425  4c25faf9  ok
    norm             11077        31675  7703cd00  ok
    total           169554       497851

That is 2.94 cycles per instruction. `make cycles` gives 497328. The
FPU's unit takes 8 cycles for an `ADD` and 9 for a `MUL` of normal
operands, and the FPU about 2 more for the command.

`make test` also runs `float.c` as `build/float_inline.bin`, translated
with nicewasm's `--inline-fpu`, which writes the FPU's accesses in place
of most calls of the float library. The program takes 7530 words, 294
more, and the emulator gives:

    phase      instructions       cycles  result
    convert          28200        28226  97943df8  ok
    dot32             2700         2726  c0c723f7  ok
    dot64             3878         3904  ba3319ea  ok
    mandel           41548        41574  4c25faf9  ok
    norm              8077         8103  7703cd00  ok
    total            84403        84533

That is 50% fewer instructions than with the calls. On the pipelined core
it takes 262214 cycles, 47% fewer than 497851, at 3.11 per instruction,
and `make cycles` gives 247967. The top-level `make slow` runs `float`
and `float_inline` on both cores, and `release.py figures` checks that
this section quotes their cycles on the pipelined core.

## Dhrystone

`dhrystone/` holds Dhrystone 2.1 by Reinhold P. Weicker: `dhry.h`,
`dhry_1.c`, and `dhry_2.c`, from his 1990 posting to alt.sources, as
extracted in [Keith-S-Thompson/dhrystone](https://github.com/Keith-S-Thompson/dhrystone)
(`v2.1`). It is the benchmark that small processors publish numbers
for. The files state no license, and the MIT license of this repository does not
cover them (README.md). Whoever redistributes them must find out the terms
for themselves; the headers ask only that results be sent to the authors. It needs `malloc`, `strcpy`, `strcmp`, `printf`, and `scanf` from
the C library, and reads the number of runs from the console,
`dhrystone/dhry.input`.

The port is a system of its own, `NICE`, beside the original's `TIMES`,
`TIME`, and `MSC_CLOCK`, and changes only lines under `#ifdef NICE`, and
one `#ifndef` in `dhry.h` that would otherwise choose `TIMES`. The timer
is `nice_cycles`. The original times the runs in seconds, and needs a run
of two seconds. The port prints
the cycles of all the runs and of one run, and the Dhrystone MIPS per
MHz, 10⁶ / (1757 × cycles per run), where 1757 Dhrystones per second is
the VAX 11/780 that defines 1 DMIPS, with three decimals in integer
arithmetic, for any number of runs from 1. Given 0, or no number, it says
that the number must be at least 1, and `main` returns 1.

The sources are K&R C, so `make wasm` compiles them as C89. It follows
the ground rules in `dhry.h`: `dhry_1.c` and `dhry_2.c` are compiled
separately, and `-fno-inline` keeps the procedures apart. Inlining them
would take about 7% off the instructions. `main` returns no value, so R1 means
nothing at the end.

`dhrycheck.py` checks the output against a table of its own: the 22
final values in order, with their names and their "should be" lines,
where `Arr_2_Glob[8][7]` is the number of runs plus 10 and the two
`Ptr_Comp` are one address, not 0; the number of runs, which `--runs`
gives it from `dhry.input`; and the three result lines, which must agree
with each other and with the number of runs. `make test` runs it on the
emulator's output and `make core-dhry` on the core's.

100 runs, with the quick instructions (#252):

| Where | Cycles per run | DMIPS/MHz |
|---|---|---|
| emulator (one cycle per instruction) | 1493 | 0.381 |
| multi-cycle core | 14605 | 0.038 |
| pipelined core | 2243 | 0.253 |

The emulator's row counts instructions. The program prints DMIPS/MHz truncated to three decimals. For comparison, Arm gives 0.87
DMIPS/MHz for the Cortex-M0 under the ground rules, on its Cortex-M0
product page. The translation
through wasm accounts for much of the gap, judging by the ratios of
`hand.nasm` above.

## CoreMark

`coremark/` holds CoreMark by EEMBC, the benchmark that small cores
now publish numbers for, as CoreMark per MHz. It comes from
[eembc/coremark](https://github.com/eembc/coremark) at commit 1f483d5
(2025-05-01). It is under the Apache License 2.0, and EEMBC's trademark
agreement allows the name CoreMark only for the results of an unmodified
copy. Both are in `coremark/LICENSE.md`. So `core_list_join.c`,
`core_main.c`, `core_matrix.c`, `core_state.c`, `core_util.c`, and
`coremark.h` are upstream's files, unchanged. Upstream's `coremark.md5`
is not copied: its sum of `coremark.h` predates a fix of a typo in a
comment there. The port is `core_portme.c` and `core_portme.h`, which
the run rules let a port change, made from upstream's `barebones/`.

The port:

- reads seeds 1 to 3 and the iterations from the console with `scanf`,
  as C integers, so one `coremark.wasm` serves every run. `0 0 0x66` are
  the performance seeds, `0x3415 0x3415 0x66` the validation seeds, and
  0 iterations has CoreMark time itself for 10 seconds or more. Without
  four numbers, or with fewer than 0 iterations, it says so and exits
  with 1.
- keeps the 2000 bytes of data in a static array, without `malloc`.
- times with the cycle counter of DEVICES.md §3, with `EE_TICKS_PER_SEC`
  the clock of a board, 100 MHz unless `NICE_CLOCK_HZ` says otherwise
  at build time. So the seconds and the iterations per second that it
  prints are those of a board at 100 MHz. On the emulator a cycle is an
  instruction.
- has `HAS_FLOAT` 1, for the seconds, the iterations per second, and
  the `CoreMark 1.0` line, which CoreMark prints only with it, after the
  timer stops. Its `printf` and `scanf` join the float library, as
  Dhrystone's do.
- keeps the ticks in 32 bits, as `CORE_TICKS`, which hold 42.9 seconds
  at 100 MHz. The run that CoreMark times itself takes 11 to 22 seconds.
  A longer one makes the port print an `ERROR!` line.
- prints two lines of its own after CoreMark's, from all 64 bits of the
  cycles: the cycles of one iteration, and the iterations per million
  cycles, CoreMark/MHz, with three decimals in integer arithmetic.

`make wasm` builds it with `--target=wasm32 -mbulk-memory -O2`, which
it prints as its compiler flags, and with the version of clang, which
belong in a reported result.

`coremarkcheck.py` checks the output. CoreMark checks the CRCs of its
list, matrix, and state for both sets of seeds itself, and the script
checks them again against the known values of `core_main.c`. The final
CRC depends on the iterations, so the script holds its values for 1, 10,
and 2000 iterations, taken from builds of `coremark/` for the host with
gcc and clang, which agree, and not from niceemu. After one iteration it
is the list's CRC, which `core_main.c` gives.
It also checks that the run is of the given seeds and iterations, that
there is no `ERROR!` line but the one for a run shorter than 10 seconds,
that that one is there exactly when the run is shorter, and that the
port's two lines agree with the ticks. `make test` runs both sets of
seeds for 10 iterations on the emulator, and `make native` the same on
the host. `make core-coremark` runs one iteration on a core, of the
performance seeds, or of `CM_SEEDS=valid`. The top-level `make slow`
runs it on both cores ([release/RELEASE.md](../release/RELEASE.md)).

The run rules ask for at least 10 seconds for a result that is
reported, and for a simulator a fixed number of iterations instead. So
the figures here count cycles and are not CoreMark scores; that needs a
board and the run of 0 iterations. With the quick
instructions (#252):

| Where | Iterations | Cycles per iteration | CoreMark/MHz |
|---|---|---|---|
| emulator (one cycle per instruction) | 10 | 674038 | 1.483 |
| multi-cycle core | 1 | 6562033 | 0.152 |
| pipelined core | 1 | 1047822 | 0.954 |

The pipelined core takes 1.55 cycles per instruction, against 1.50 in
Dhrystone. On the emulator the run of 0 iterations makes 2000, which
take 1348105256 instructions. For comparison, Arm gives 2.33
CoreMark/MHz for the Cortex-M0, in its Cortex-M Processor Comparison
Table of 2023. As with Dhrystone, the translation
through wasm accounts for much of the gap.

## The raycaster

`ray.c` is a small raycaster on the bitmap mode of DEVICES.md §1.12, to
measure the frames a second that a translated C program draws. A camera
circles in a room of 16 by 16 cells, and turns as it goes. Each frame
casts a ray for each of the 320 columns through the grid, steps it from
line to line of the grid until it hits a wall, and draws the column: the
ceiling, a texture of 32 by 32 of one of four kinds of wall, darker on
the walls that face north or south, and the floor, a byte a pixel, into a
frame of 80 KB in its memory. `nice_bitmap_copy` copies it to the screen.
All of it is in integers and fixed point, a sine of Bhaskara I's
approximation included, so a frame is the same everywhere.

The console gives the number of frames, whether to wait for the frame
counter before each copy, and the views to step by from one frame to the
next. In 64 views the camera turns once, and in 128 it goes once round
its circle. Without input, it draws 8 frames, 16 views apart, which turn
it 1.75 times, so that every wall
and side is in the frames that are checked, and does not wait. 0 frames
draws on and on, and `make ray-window` gives `0 1 1`. For each frame, it prints the cycles of
the drawing and of the copy, and an FNV-1a hash of the frame's words.
Then the average cycles of a frame, and the frames a second they make at
100 MHz. On the emulator a cycle is a step, so there that line says
little.

`rayexpected.py` computes the hash of each frame again in Python, from
the description in `ray.c`, and checks an output against it. `make
test` runs 8 frames of both builds on the emulator, `make native` the
same on the host, and `make core-ray` 2 frames, `RAY_CORE_FRAMES`, of
one build on a core, all 16 views apart. `make ray-window` draws in
`niceemu --window`, waiting for each frame, until the window is closed.

It runs as `ray`, translated as it stands, and as `rayfast`, translated
with `RAY_FAST`, `--trust-alignment --byte-windows`. The byte windows
store a pixel in one instruction instead of a read, a merge, and a write
of its word, which halves the drawing. The averages of the 2 frames of
`make core-ray`, views 0 and 16:

| Build | Where | Draw | Copy | Frame | Frames a second at 100 MHz |
|---|---|---|---|---|---|
| `ray` | emulator, steps | 1554456 | 23065 | 1577521 | |
| `ray` | pipelined core, cycles | 2042981 | 84541 | 2127522 | 47.0 |
| `rayfast` | emulator, steps | 808629 | 23063 | 831692 | |
| `rayfast` | pipelined core, cycles | 1039635 | 84539 | 1124174 | 88.9 |

So `rayfast` draws a frame in each frame of a display at 60 Hz, 1666667
cycles at 100 MHz, with 33 % to spare, and `ray`, which waits for every
second count, at 30. The pipelined core takes 1.29 to 1.31 cycles per
step in the drawing. The places of the other code do not move the
figures, as each function and loop starts at an even address: with a
word more before `lib.nasm`, the model of `pipecycles.py` gives the
same cycles (#234). The runs take 6 and 4 minutes in nvc.

The copy is the C library's `nice_bitmap_copy`, which calls the routine
of `lib.nasm` with the frame's word address, `nice.base` plus its byte
address over 4 (WASM.md, The module `nice`). The routine copies 16
words to a pass of its loop, at 1.1 steps and 4.1 cycles a word, so the
copy is the same in both builds: 0.85 ms at 100 MHz, well ahead of the
display's 16 ms, so a copy that starts at the change of the frame
counter shows no tearing.
