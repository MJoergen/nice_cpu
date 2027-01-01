# History

How the repository got to its present state, moved out of the other
documents so that they describe only what is true now. The specification
is [ISA.md](ISA.md). The reasoning behind each ISA decision and the reviews
of the tools are in [review/](review/). The open items are the
[issues](https://github.com/MJoergen/nice_cpu/issues).

## The ISA for the pipelined core

ISA.md used to say that every memory access, instruction fetches included,
happened exactly once, in program order, and never speculatively. A pipeline
must fetch ahead, and a Harvard core cannot keep its two buses in one
order, so ISA §8.2 was split into instruction fetches and data accesses,
§8.3 was made to say that instruction fetches never reach I/O devices,
§7.1 was changed to check for interrupts "before each instruction" instead
of "before each instruction fetch", and §5 and §9.4 were made to name the
two kinds of access. §9.4, the mapping of WebAssembly, is
[translator/WASM.md](../translator/WASM.md) now. Appendix B records the two rules.

## The pipelined core

- The first version of the core read the registers in WRITE, with no bypass
  at all, and formed the sums there too. That put a register mux, an adder,
  the shifter or the ALU, and the register write in one cycle, and held the
  clock to about 49 MHz. It was re-timed for 100 MHz on 2026-10-19, so that
  PREPARE reads the registers and forms the operand values, addresses, and
  shift counts ([review/pipeline-timing.md](review/pipeline-timing.md)).
- Until 2026-10-20, WRITE took all read data in the cycle of its ACK,
  straight from the bus. In NiceMonMEGA65 the path from the block RAM
  through the ALU into FETCH held the clock to about 78 MHz. Now only data
  that goes into a register takes that way, and the rest comes from DBUS's
  FIFO a cycle later ([review/pipeline-timing.md](review/pipeline-timing.md),
  Read data).
- Until 2026-10-21, WRITE put each store straight onto the data bus, and
  held it there until the bus accepted it. In NiceMonMEGA65 the path from
  WRITE's decision to store through the system's address decode into the
  block RAM's write enable held the MEGA65 R6 just below 100 MHz. Now a
  store goes out from a register in DBUS a cycle later
  ([review/pipeline-timing.md](review/pipeline-timing.md), Stores). On
  2026-10-23 a store into the math unit was made to retire when it goes
  into the register, as one into memory does, which saved 0.39% of the
  translated benchmark's cycles and 0.08% of `hand.nasm`'s. It was
  reverted as a won't fix: too little for a special case of the I/O
  range.
- The timing of the pipelined core was closed on 2026-10-23. In
  NiceMonMEGA65 the R6 met 100 MHz and the Nexys4DDR 90 MHz, with 0.174 ns
  and 0.043 ns of slack at 4cd869e ([review/pipeline-timing.md](review/pipeline-timing.md),
  In the system). Further fixes are a won't fix: WRITE's decisions, the
  flush and the end of its micro-operation, into the enables of
  PREPARE's and WRITE's registers (a real fix needs WRITE to know a cycle
  ahead that it will be free, or a buffer between PREPARE and WRITE with
  its own register hazards), WRITE's ALU into its own next state, FETCH's
  next address from its ring, and `irq_ready_o` being combinational from
  WRITE.
- The same first version merged the adjusted destination of a register in
  mode 001 or 010 into one write, and found every jump target through the
  ALU. Now three rare cases take WRITE two cycles (MICROARCH.md §7.4).
- The first version had no speculative reads. The
  numbers of MICROARCH.md §5.6, measured on 2026-10-15, decided that FETCH
  reads two words a cycle, that a register written by the previous
  instruction is read without a wait, and that R14 is too. The table was
  measured again on 2026-10-19, on the optimized translation: data reads
  went from 25.9% to 11.3% of the instructions, and a data read after a
  store from 15.3% to 0.3%, but a read after a conditional jump from 0.9% to
  5.5%. The decisions stood. Speculative reads were a won't fix on these
  percentages alone. The testbench then counted the core's own waits on
  the benchmark (MICROARCH.md §5.3), and confirmed it: the waits that a
  speculative read could remove are 0.006% and 0.18% of the cycles. An
  earlier count, made before the early redirect of backward jumps, gave
  0.007% and 1.5%.
- The proof of the data bus port found that a read could go out in the
  cycle WRITE puts a store on the bus with three requests in flight, which
  made five. It also found that the write data changed on the bus while a
  read was stalled. PREPARE now counts that store, and DBUS drives 0 for a
  read.
- Before the re-timing, the translated byte accesses read their shift count
  from a table in memory, which was 3% of the benchmark's instructions.
  They now compute it in a register ahead of the bounds check.
- The fetch statistics (MICROARCH.md §8.1) were a device of their own at
  `0xFFFFFF50`–`0xFFFFFF7F`, and ordinary memory in the emulator. On
  2026-10-20 they became part of the performance counters of DEVICES.md §3,
  at the same addresses, and the emulator reads them as 0.
- Until 2026-11-06 (#125), the fetch statistics judged the size of FETCH's
  buffer: 48 words at `0xFFFFFF50`–`0xFFFFFF7F`, with a histogram of the
  words in the buffer, the fewest and the most, the cycles DECODE waited
  for words or was busy, the cycles FETCH had no room, the pairs and words
  fetched, the stalls of the instruction bus, the jumps, and the flushes.
  The buffer was then settled at 16 words, so they became a cause for each
  cycle and the flushes by cause, in 32 words at `0xFFFFFF60`–`0xFFFFFF7F`.
- Until 2026-11-07 (#141), WRITE told the cause of a cycle in the cycle
  itself: W_RETIRE from its retire, and W_LATE from the ACK of a read.
  That loaded the paths from `dbus_ack_i`, and in the `timing` flow on
  the MEGA65 it left the system 1.344 ns there, from 2.204 ns in V1.7,
  so NiceMonMEGA65 missed 100 MHz by 0.135 ns. WRITE now reports what it
  does without the ACK, and the pipeline adds W_RETIRE, W_EMPTY, and
  W_LATE from registers, a cycle later. Every cause stays as it was.
- MICROARCH.md §3 and §5.1 once had DECODE read three registers, with
  bypasses from WRITE. The core now reads them in PREPARE, one stage
  before WRITE (hdl/ASSUMPTIONS.md item 1).
- The pipelined core became the default core (753100a): `CORE` in `hdl/`
  and `bench/`, `G_CORE` of `tb_core`, the `--core` option of the test
  scripts, and the CI job default to it, and the documents call the
  multi-cycle core the variant. Before, the multi-cycle core was the
  default.
- Both cores give their registers on `regs_o` (77d6ac6). NiceMonMEGA65
  had read `retire_o.regs` of the pipelined core, which is WRITE's next
  state before the register, and a copy of it ended WRITE's longest paths.
  `regs_o` comes from the registers themselves.
- Until 2026-10-21, DECODE's enables came from PREPARE's decisions against
  WRITE in the same cycle, and WRITE read the vector of an interrupt entry
  straight from the bus. Now DECODE keeps a micro-operation that PREPARE
  does not take in a skid register (bb8fdb6), and WRITE issues the vector
  read through DBUS's register, as it does a store. An interrupt entry
  takes a cycle more, and the benchmark 0.12% fewer cycles.
- Until 2026-10-22, WRITE's redirect reached FETCH in the cycle of the
  flush. Now it comes from registers, a cycle later (1a41b0c), so that no
  path runs from WRITE's decisions through FETCH's adders. A jump that
  WRITE resolves costs 7 cycles over a fall-through, from 6.
- Until 2026-10-24, DECODE redirected FETCH only for jumps with the
  condition "always", and WRITE resolved every conditional jump (issue 46
  on GitHub). Now DECODE predicts a backward conditional `ADD PC, PC,
  offset` taken (MICROARCH.md §5.4), and `bench/hand.nasm` and
  `simple.nasm` close their loops with it, where they had `MOVE PC,
  label`. On the pipelined core the phases of `hand.nasm` went from
  1384879 to 1287563 cycles, 7.0% fewer, and by `bench/pipecycles.py`
  `simple.nasm` took 5.7% fewer. `bench.c` took the same. The model of
  `pipecycles.py` then gained the wait of a read for an older jump
  (MICROARCH.md §5.3, rule 2), which only an `ADD` into R15 that DECODE
  resolves makes cost a cycle.
- Later on 2026-10-24, the layout of `hand.nasm` took advantage of the
  predictor too (a517599): `bst.dup` moved out so that `bst.new` falls
  into `bst.next`, the conditional returns of heapsort jump to a shared
  `MOVE PC, @SP++`, and `str.diff` stands before `str.cmp`, a predicted
  jump back. `hand.nasm` then took 1252613 cycles, 9.6% fewer than without
  the predictor, not 7.0%. And nicewasm closed its loops with the
  predicted jump (f678c7b): `bench.c` went from 2384635 to 2357155 cycles
  on the core (cfdebb5), 1.2% fewer.
- Until 2026-10-24, DECODE's `emit_o` and PREPARE's `move_o` depended on
  the next stage being ready (aebd390). They became `valid_o`, which does
  not, and WRITE's `accept_o` became `ready_o`. Each taking stage ANDs
  valid and ready itself, so the cycle counts did not change.

## The counters at a halt

The emulator's cycle counter stopped at a halt, and the cores' did not.
On 2026-10-23, `perf` got `run_i`, so that a system can drive it with "the
core is running", and the cycle counter stops at a halt (8463689). On
2026-10-24, `fetch_stats` got it too (40e709f), since a read of the
statistics after a halt changed them. Both default to `'1'`, so a system
that does not drive `run_i` sees no change.

## Merged interrupt requests

The rules of ISA.md for interrupts (below) once left open which vector a
request kept when it found one of its kind pending. The emulator kept the newer vector for `--irq` and
`--nmi`, and the older for the timer. On 2026-10-22 the rule became that
the first vector is kept, in the emulator (2b7a24e) and in both cores.

Until 2026-11-10, a request merged with any pending one of its kind,
whatever raised it. The timer was the only source of IRQ then, so nothing
showed the difference. With the console's receive interrupt (#153), the
rule became that a request merges only with one of its own source
(73ba521). The cores had asked for an IRQ vector that stays stable until
ready. They now let it change, as they take the vector of the cycle of
ready, so that a merge can put the timer's request ahead of the
console's that waits (a4da0a9). The word at `0xFFFFFF02`, now
`CONSOLE_IRQ`, was reserved for I/O, and memory in the emulator.

## The random test programs

`hdl/test/random_prog.py` was changed on 2026-10-15 to make jumps shorter,
registers more local, and interrupt routines return. These are the numbers
of `random_stats.py` for seeds 31 to 90 before and after:

| | before | after |
|---|---|---|
| Steps in the program, not in the low words or empty memory | 72% | 88% |
| Program instructions that run at least once | 24% | 56% |
| Interrupt requests taken, of those raised before the run ended | 19 of 115 | 90 of 195 |
| Runs that reach the step limit | 25 of 60 | 26 of 60 |

On seeds 1 to 30, a register read right after its write went from 16% to
33% of the instructions, and jumps from 16% to 24%.

On 2026-10-23 the program began with `?I RTI`, INT became `?!I` in 95% of
its uses, and RTI `?I` in 80%. A write of VBASE put the vector table among
the low words, where an entry held 0 or CODE, or a word that a store
changed, so that an interrupt did not return and the next INT halted. For
seeds 1 to 90, the INT halts fell from 15 to 2, and the interrupts taken
rose from 207 to 316 of about 405. The RTI halts rose from 1 to 15, and the
runs that halt before the step limit stayed at about 35 of 90. Seeds 1 to
1000 then passed on both cores, with `make random-sweep`.

By 2026-11-06, 20 of seeds 1 to 90 halted before the step limit: 10 at
a reserved word, 7 at an RTI outside a routine, 2 at a HALT, and 1 at an
INT. Six of the RTI halts were the `?I RTI` at CODE, reached by the jump
back to the start after a write of SR had set I. Six of the reserved
words and both HALTs were the generator's own, and the rest were words
that stores had changed, in the program or in words 0 to 2, where an
interrupt goes whose vector table entry holds 0. The program now clears
I before the jump back, HALT is a fifth as common and the reserved
words two fifths, and `@R0`, `@--R0`, and `@R0++`, which store to word 0, are no
longer destinations. For seeds 1 to 90, the runs that halt before the
step limit fell to 7, all at a reserved word that a store wrote. Until
then `random_stats.py` showed the hazards of the first seed only,
because `bench/hazards.py` stops at the first `Stopped` line.
The new programs of `make test` then failed on the multi-cycle core in
seed 27, where a register reached the emulator's character ROM at
`0xFFFE2000`, which the core's memory model does not have. The random
runs now pass `--no-font` to the emulator, which makes its font RAM and
character ROM ordinary memory, as `--no-cycle-counter` does the counters.

Until `V3.1`, `make test` ran 30 random programs for 3000 steps each, and
the first 8 again with pauses. The steps were the range over which the
interrupt requests of a run were spread. Without interrupts they bought
little: a program ends in a loop that a jump back closes, and ran 34% of
its instructions in 3000 steps as in 300. Of the 30, 21 spent their last
2735 steps or more in a loop of at most 13 instructions, and seed 30 ran
one word 2983 times, a `JMPR` back to itself. So the 30 runs reached
3393 different instructions in 86187 steps. Since the seventeenth review
there are 100 programs of 300 steps, 30 of them again with pauses, and no
jump back goes to itself: 11169 different instructions in 29687 steps,
in less than half the time.

## The size and speed of translated code

The code that the translator writes is about half the size it was, after four steps with no change
to WASM.md. Using locals and constants directly as
operands made `test/safe.zig` 19% smaller (12353 to 9941 words) and the
float library 31% smaller (29569 to 20317). A short inline path for
memory accesses made them 12% (to 8730) and 2.5% (to 19808) smaller
again. Helpers for `i64` shifts, and short inline code for a shift by a
constant, took them to 8670 and 18723. Locals in registers, jumps on the
flags after a comparison, and results written straight to a local took
them to 7139 (18% less) and 14565 (22% less). In all, `test/safe.zig` is
42% smaller and the float library 51%.
[doc/review/code-size-plan.md](../doc/review/code-size-plan.md) has the
measurements.

On 2026-10-16, virtual registers with a register allocator, and frames
without a frame pointer, took `test/safe.zig` from 7131 to 6338 words
(11% less) and the float library from 14308 to 8022 (44% less). They
took the benchmark in [bench/](../bench/) from 3359061 to 2539669
instructions (24% fewer).

Later on 2026-10-16, cheaper memory accesses took the benchmark from
2539669 to 1875636 instructions (26% fewer): one compare for the bounds
and the alignment of a word access, word indices computed from array
indices, and inline accesses of 1 and 2 bytes. Their stubs after the
epilogue made `test/safe.zig` larger, from 6338 to 6691 words (6% more),
and left the float library the same size.

After that, the work on the flags, on constants, and on jumps of the
README sections above took the benchmark from 1875636 to 1778350
instructions (5% fewer), and from about 2994000 to about 2634000 cycles
(12% fewer) on the pipelined core of doc/MICROARCH.md, by the estimate
of bench/pipecycles.py. The flags of a comparison or a load used directly, and
multiplications by constants as shifts, saved the most, and copies of
an interpreter's dispatch and conditional instructions in place of
short jumps the next most. `test/safe.zig` became smaller, from 6691 to
6577 words (2% less), and so did the float library, from 8028 to 7454
(7% less).

Then `i64.mul` by a constant inline, loop exits in place of a `br_if`
back, and helpers for traps and for the stubs of word accesses took the
benchmark to 1830683 instructions and about 2448000 cycles, and
`test/safe.zig` to 5242 words and the float library to 7149, counted as
the words of the translated module in a program.

On 2026-10-19, one compare for a group of word accesses, an early
return before the prologue, tail calls, and the longer arm of a diamond
as the one that falls through took the benchmark from 1830683 to
1785571 instructions (2.5% fewer), and from about 2448000 to about
2344000 cycles (4.3% fewer). The diamonds saved the most, in heapsort,
and the shared compares the next most. `test/safe.zig` became smaller,
from 5242 to 5215 words, and so did the float library, from 7149 to
7089, and the benchmark's module, from 8853 to 8632. Of that, 191 words
in the benchmark came from no longer copying short tails into the
stubs.

Later on 2026-10-19, instructions moved from after a data read to the
slot between it and a conditional jump just before it, mostly the jump
to the stub of a word access, took the benchmark from about
2344000 to about 2306000 cycles (1.6% fewer), with the same 1785571
instructions. The reads that wait for a skipped jump went from some
94500 to some 56800 cycles. The vm saved the most, then heapsort and
crc32. `test/safe.zig` became 5224 words, not 5215, the float library
7083, not 7089, and the benchmark's module 8658, not 8632.

After that on 2026-10-19, a constant word offset in the word operand of a
word access, in place of the `ADD` that computed its word index, took
the benchmark from 1785571 to 1737715 instructions (2.7% fewer), and
from about 2306000 to about 2283000 cycles (1.0% fewer). Heapsort saved
the most, then bst and crc32. The vm and strings took some 5000 cycles
more with the same instructions, since their code and data moved,
which changed the timing of fetches and reads. `test/safe.zig` and the
float library stayed 5224 and 7083 words, and the benchmark's module
became 8657, not 8658.

Last on 2026-10-19, no bounds check for an access whose index or base
has a known bound, and instructions moved to between the write of an
address register and the access that uses it, took the benchmark from
1737715 to 1729523 instructions (0.5% fewer), and from about 2283000
to about 2273000 cycles (0.4% fewer). All of the instructions, and
most of the cycles, are crc32's: its table lookup, `table[(crc ^ b) &
255]`, has no compare. `test/safe.zig` became 5182 words, not 5224,
the float library stayed 7083 words, and the benchmark's module became
8623, not 8657.

Then, still on 2026-10-19, the accesses of 1 and 2 bytes took their
shift count from a register, computed with the word index before the
bounds check, in place of a table in memory, and rotations in place of
shifts (below). That is for the core as it is since it was re-timed
for 100 MHz the same day, which formed every shift count in PREPARE: a
count read from memory cost a cycle more in WRITE. A store of 1 or 2 bytes is an
instruction longer, but one of a constant 0 is one shorter, and the
loads are as long as before. The benchmark ran 1730635
instructions in its phases, not 1729523. By `bench/pipecycles.py`, the
phases took 2128130 cycles, not 2154905 (1.2% fewer), with the model as
it was, `--flush 5`, and 2199014, not 2282080 (3.6% fewer), with the
rules of the re-timed core, `--shift-mem 1 --shift-reg 1 --sum-wait 1
--dest-adjust 1`. The byte loads no longer wait for their address
register or for a second read on the bus. `test/safe.zig` became 5171
words, not 5182, the float library stayed 7083 words, and the
benchmark's module became 8560, not 8623.

Until 2026-11-13 the float library in software, `runtime/float.nasm`, was
the only one, and `nicebuild.py` joined it to every program with floats.
Then the FPU of DEVICES.md §11 came, with `runtime/float_fpu.nasm` on it
(#161), and nicebuild joined that one unless with `--no-fpu`. On
2026-11-15 the float library in software went, with `--no-fpu` of
nicewasm and nicebuild and the `NO_FPU=1` builds (#184): a program with
floats needs the FPU since. It was `runtime/float.zig` and parts of
Zig's compiler_rt, compiled to `runtime/float.wasm` and translated as
the library module `float`, 6844 words joined to a program, of which
256 were its stack. The same day, the functions of `math.h` became
routines of `float_fpu.nasm` on the FPU's functions, in place of
musl's code, but for the reduction of a huge argument of `sin`, `cos`,
and `tan`. A program that used all of them had 23413 words of them,
and then 7268, and 5723 since a call is one word (#192). Until
2026-11-26, the FPU's `SIN`, `COS`, and `TAN` gave a NaN from
2²⁰·π/2 on, and the C library's `sin.c`, `cos.c`, and `tan.c` called
musl's `__rem_pio2_large` and kernels there. Then the FPU reduced any
finite argument by the digits of 2/π, which the step `KX` reads from a
table, and `sin`, `cos`, and `tan` became routines of the float library
as the others, which left 880 words of C, musl's `frexp`, `modf`,
`fmin`, and `fmax` (#185). musl's `exp(1)` was the double nearest e; the FPU's
is the double above, as fdlibm's. musl's `acosf(-1)`, `acosf(0)`, and
`atanf` of an infinity were the float below π or π/2; they are now the
nearest. On the emulator, `sin` took some 670 steps and `pow` 1500, and
6500 and 15000 without the FPU. Until
2026-11-14 nicewasm reserved only the start of a library module's
memory with `--library-memory`, and of a program's in a ROM with
`--ram-bytes`, and nicebuild had `--ram-bytes` too. `--memory-bytes`
took the place of all three, for any module (#165).
`translator/test/diff_fuzz.py` still knows the old name, for a
translator from before.

## The benchmark

- The list of improvements from a look at the translated test programs on
  2026-10-15 was done from 2026-10-16 to 2026-10-19: a register allocator
  in place of frame words, inline memory accesses with one compare for the
  bounds and the alignment, a constant offset in the word operand, one
  compare for a group of accesses, no compare for an index with a known
  bound, flags from the operation before a branch, no mask for a constant
  shift count, conditional instructions in place of short jumps,
  multiplications and divisions by constants, and shift counts of the byte
  accesses in registers. `bench/` went from 3359061 to 1730635
  instructions, and from about 5.55 to about 2.20 million cycles by
  `bench/pipecycles.py`, 2.28 million on the pipelined core.
- A differential fuzzer (`translator/test/diff_fuzz.py`) built in the
  reviews of 2026-10-19 also compared a trap's R2 by wasm instruction. It
  found two bugs in the early return that `fuzz.py` and `run.py` had
  missed.

- On 2026-10-15, before the translator's register allocator and inline
  memory accesses, the hand-written program was 6.8 times shorter in
  instructions and 7.3 times faster in cycles on the multi-cycle core, and
  the translated code took 12.6 cycles per instruction, because more of its
  instructions had constant words and memory operands.
- Before the re-timing of the core, on the older translation of 1729523
  instructions, the pipelined core took 2330619 cycles for `bench.c` and
  1214194 for `hand.nasm`. The new byte accesses saved cycles in `crc32`,
  `vm`, and `strings`, and the re-timing's new waits cost `hand.nasm` 0.2%.
- `rng64` in `hand.nasm` ran at 1.5 cycles per instruction on the pipelined
  core when the multiplier still took longer than two cycles.
- Before DECODE predicted backward conditional jumps taken (MICROARCH.md
  §5.4), at commit 1a41b0c, the pipelined core took 2384635 cycles for the
  1681080 instructions that `bench.c` then had, 1.42 per instruction, and
  1384879 for the 491617 of `hand.nasm`, 2.82, which was 8.0 and 4.0 times
  faster than the multi-cycle core. With the prediction, and both programs
  closing their loops with such jumps, `hand.nasm` took 1252613 cycles at
  98d2bed, 9.6% fewer, and `bench.c` 2357155 for 1652811 instructions,
  1.2% fewer.
- With a bubble of 5 after a jump taken in WRITE, as the model of
  `bench/pipecycles.py` had before, its totals were 7.5% and 15.7% below
  the pipelined core's.
- Until 2026-10-21 the model charged a jump taken in WRITE 7 cycles,
  where the core's bubble was 6, because 7 brought its totals closer to
  the core's: 3.1% and 7.6% below them, against 4.7% and 11.8% with 6.
  The core's retire log (`G_RETIRE_LOG` of `hdl/test/tb_core.vhd`),
  compared with the model step by step (`pipecycles.py --retires`),
  showed that the extra cycle stood in for five rules the model lacked: a
  read is on the bus a cycle after PREPARE loads it, since the request is
  a register; a jump that DECODE resolves costs 3 cycles, not 2, which
  `hdl/test/bubble.nasm` measures as 2 behind its read of the cycle
  counter; every data read waits for an older write of SR, not only a
  conditional one; an access to another slave of the data bus waits a
  cycle after the last ACK; and FETCH's buffer holds 16 words, not 8. A
  read after a skipped jump, which the model had made wait a cycle, may
  go in the cycle the jump leaves WRITE, at no cost. With these, and a
  bubble of 6, the model was within 0.03% of the core at e8c36af in every
  phase of both programs.
- Meanwhile the core gained DBUS's store register, DECODE's skid
  register, and WRITE's redirect from a register, which made its bubble
  7, and the model, with the old rules, fell 5.2% and 13.1% below it.
  The retire log showed what to add: FETCH starts a cycle later after
  reset; a store into the I/O range retires when the bus takes it; FETCH
  waits for a store in DBUS after DECODE's redirect; and DECODE takes an
  instruction once the last micro-op before is split off into skid_r.
- Until 2026-11-26 the model let PREPARE load a read in the cycle a
  store into the I/O range retires, the cycle the bus takes it, where the
  core loads it a cycle later (#206). A read of the math unit's result
  waits for the unit anyway, so the model got its data right, but freed
  PREPARE a cycle early, which showed only where a redirect could not
  hide the cycle: the model took 255 cycles fewer than the core in
  `rng64` of `hand.nasm`, one for each jump back to `rng.buf`, an odd
  address. Other reads came a cycle early: 268 cycles in `bench.c`, at
  the return of `___console_putc`, which reads the stack right after the
  store to the console. And the model counted as the math unit's a cycle
  that the core counts as the bus's, 4608 in `rng64` of both programs.

## The assembler's checks

On 2026-10-20 (af454a6) the assembler began to warn about a lone word on
an indented line that it read as a label, such as a misspelled `HALT`. It
checked the symbols of every `.EQU` value once the labels were known, also
when the name was never used, and reported each on the `.EQU` line. `INT`,
`.BLK`, and `.RES` took their value before it wrapped.

## The start-up code for a monitor

The runtime library once had `start_mon.nasm` and `start_wasm_mon.nasm`,
start-up code for a program that a monitor in ROM loads at `0x8000` and
calls as a subroutine. ABI.md described them under "Programs under a
monitor". They were removed on 2026-10-20 (68f9b0b), because the monitor
and the system around the core belong in
[NiceMonMEGA65](https://github.com/MJoergen/NiceMonMEGA65). They came
back on 2026-10-30 ([#87](https://github.com/MJoergen/nice_cpu/issues/87)),
with `start_wasm_trap_mon.nasm` as a third, for the ROM monitor of
NiceMonMEGA65 (MJoergen/NiceMonMEGA65#24): the start-up files are the
only ones with `.ORG`, and `_exit` was in
`lib.nasm`, so no other repository could supply them. The entry registers
of the monitor and the putc vector are new
([#88](https://github.com/MJoergen/nice_cpu/issues/88)). Until then
`_exit` was a `HALT` in `lib.nasm`, and `nice_putc` and `nice_print`
wrote the console directly, as did the C library's `nice_putc`, in C, so
no hook in `lib.nasm` could have reached `printf`.

Until `V4.0`, the monitor's ROM took `0x0000`–`0x7FFF`, and a program
under it was assembled at `0x8000`, so a ROM had at most 32K words, and
NiceMonMEGA65's was nearly full. Since 2026-12-17
([#257](https://github.com/MJoergen/nice_cpu/issues/257)) the program is
at `0x40000`, the RAM's first word on a system whose RAM repeats, and the
ROM has the size that the system gives it. The demo moved with it: its
variables were at `0xA000`, and F11 tested the RAM from `0xB000` to
`0xCFFF`.

## The end of the input and the keyboard

Until 2026-10-30, the end of the host's input, a break on a board's UART
or a half-close or disconnect on the emulator's TCP link, dropped the
keyboard's bytes too until the next start, so a monitor that a host left
was deaf to the keyboard until a reset
([#89](https://github.com/MJoergen/nice_cpu/issues/89)). Now the end is
the line's: the host's bytes are dropped, and the keys still reach the
program. Over TCP a new connection ends the end; before, only a start did.
The link of `hdl/src/debug_link.vhd` could not do that for a board until
later that day, when it got `rx_resume_i`
([#90](https://github.com/MJoergen/nice_cpu/issues/90)): its end lasted
until the next start, whatever the transport.

## The debug link's proof

The formal proof of `hdl/src/debug_link.vhd`, added on 2026-10-24, found
these ways for the link to use the memory when it may not:

- A request waited only for the answer to the last one. A `W` writes each
  word as it arrives, so a `W` that started a clear and was then dropped
  left no answer to wait for, and the next request could use the memory
  while the board cleared it. Now a request also waits for the clear
  (DEBUG.md §6).
- Error `02` was decided only while the program ran. A `W` sent while it
  was held could write the control register, to start it or to clear,
  and then wrap past `0xFFFFFFFF` to address 0, which the board wrote
  while the program ran or the memory cleared. Now a `W` that wraps is
  answered with `e02`, in the emulator too (DEBUG.md §3).

## PREPARE's assumptions about WRITE

Until 2026-10-28, five assumptions of PREPARE's proof were checked by no
tool: `f_takes`, `f_sr_stable`, `f_cond_stable`, and `f_run` about WRITE,
and `f_tag_grow` about DBUS. The whole core passed `G_FORMAL` only to
FETCH, so only their consequences were tested. When the proofs of WRITE
and DBUS took them on ([#59](https://github.com/MJoergen/nice_cpu/issues/59)),
three of the four about WRITE proved stronger than WRITE:

- `f_takes` asked that WRITE's micro-operation equal a model record in
  every cycle. WRITE clears only the valid bit of one it drops, and keeps
  the micro-operation of INT, valid, through `VEC_ST`. Now the record
  must match only in `RUN_ST`, and only while it is valid.
- `f_sr_stable` and `f_cond_stable` let SR and the condition change only
  when a micro-operation retires. A micro-operation of two cycles writes
  them in its first. Now they may change while WRITE holds one that may
  change them, and the condition of a later micro-operation may become
  the one PREPARE found for it.

The core was correct: PREPARE's proof holds with the weaker assumptions,
with one more invariant.

## CI's formal tools

Until 2026-10-28, CI's formal job installed Yosys 0.33 and GHDL 4.1 from
the packages of Ubuntu 24.04, SymbiYosys at its tag `yosys-0.33`, Yices
2.6.4, and Boolector 3.2.3, built from source. With that Yosys the bounded
check of the whole pipelined core did not finish a 9th cycle in 20
minutes, so it checked 8, and missed the halt and the first step after a
pause that its cover reaches at step 9. CI now installs a pinned OSS CAD
Suite, and the check covers 12 cycles. GHDL 4.1 is why the formal code
uses `srl` and `sll`.

## The debug UART's rate

NiceMonMEGA65's debug UART ran at 115200 baud until it moved to 2 Mbaud
(MJoergen/NiceMonMEGA65@a922a42). A 65535-word `r` took about 45 s then,
and `primes.bin` took 6.9 s to load, against 2.6 s and 0.7 s at 2 Mbaud.
On 2026-11-07 the tools' `--baud` default went from 2000000 to 230400,
the highest rate that the termios of both Linux and macOS have a constant
for: macOS has none above `B230400`, so `nicedbg.py` could not open a
board at 2 Mbaud there. The UART's bandwidth matters less since the board
has Ethernet. A 65535-word `r` takes about 23 s at 230400 baud, and the
demo, 4947 words, 1.8 s to load. The board follows in
MJoergen/NiceMonMEGA65#88. Bitstreams built before either change still
run at their rate, so `--baud 115200` or `--baud 2000000` fits them.

## When `halted_o` rises

Until 2026-10-24, the pipelined core raised `halted_o` once it made no new
request: no store or vector read waited in DBUS, and FETCH had no request
on the bus. ACKs of requests in flight could still come after it rose. A
board that hands the data bus to another master while the core is stopped
hid those ACKs, which was harmless only because a reset follows a halt.
With the pause of MICROARCH.md §6.1, which no reset follows, both
`halted_o` and `paused_o` wait until no bus cycle is open.

## The emulator's step limit

Until 2026-10-24 (22eacce) the emulator stopped a program after
100000000 steps unless `-n` gave another limit, with the line "Stopped
at the step limit". There is no limit by default now: a program runs
until it halts or is killed, and `-n` sets a limit when one is wanted.

## TODO.md

Until V1.0 (2026-10-27)
[TODO.md](https://github.com/MJoergen/nice_cpu/blob/V1.0/TODO.md) was the
single list of open items, ideas, and what was decided against.
Its open items became the issues #57 to #75, and its section "Decided
against" became [review/decisions.md](review/decisions.md). The reviews
before then name TODO.md for their open items. From then until V2.2 it
only pointed to the issues and to decisions.md, and V2.2 removed it.

## Release names

Until 2026-10-27 the releases were candidates, `RC01` to `RC06`, and
NiceMonMEGA65 had no tags of its own between them. Its tags `RC02`, `RC04`,
`RC05`, and `RC06` share the name of a tag here; its `RC02` pins
`4cd869e`, a commit before this repository's `RC02`. From `V1.0` on, the
releases are versions, and NiceMonMEGA65 adds a third number for its
releases that keep the submodule (release/RELEASE.md, Version names).

## Zig 0.15

Until 2026-10-27 the supported Zig was 0.15.2. The emulator moved to the
`std.Io` interface of Zig 0.17: `main` takes `std.process.Init`, the files
are `std.Io.File`, and the debug link uses `std.Io.net` instead of the
socket calls of `std.posix`, which 0.17 no longer has. `float.zig` copies
compiler_rt's `intFromFloat`, which 0.17 no longer makes public, and the
float build leaves out the block of `compiler_rt.zig` that exports all of
compiler_rt, which the files of 0.17's compiler_rt import.

The Zig modules were rebuilt with 0.17. `test/safe.zig` became 5932 words,
not 5156, with ReleaseSafe, and 11879, not 12399, with Debug. The float
library became 6895 words, not 7079. The translator's README warned
against `-fno-llvm`, because Zig 0.15's own wasm backend encoded the
initial value of `__stack_pointer` wrongly. With 0.17, `runtime/test/nicezig.zig`
built with `-fno-llvm` prints the same as with LLVM.

## `make slow`

Until 2026-10-27 (#76) `make slow` ran on one core, CORE, at a time, in
GHDL, the only simulator then: the runtime and translator programs, the
benchmark, Dhrystone, and `make sweep`, one after the other: 4.7 hours on
the pipelined core and 3.3 on the multi-cycle one at `V1.0`. Now it runs the benchmark, Dhrystone, and the stride
sweeps of `make strides` on both cores at once, in nvc (#77), and leaves
the programs to CI. `make sweep` is run only after a change to the
interrupt path.

## A clear and the halt state

Until 2026-10-28, debug link version 4, a clear kept bit 1 of the
control register, the halt reason, and the stop register. They ended only
at a start. A host that loaded a program after a halt, with a write of
`0x5` or `0xD`, then read "halted" and the old program's reason, although
the old program was gone (#79). Version 5 ends them when a clear starts,
and keeps the `h` of a halt that has not gone out yet (DEBUG.md §6).

## A pause while a console read waits

Until 2026-10-28, a pause request in the emulator took effect only after
a console read that waited for input had its byte, or the input ended. A
step at such a read waited inside the step too. So a host could not
pause a program that waited at its input, while the board, whose read
does not wait, paused at once (#56). Now a pause request undoes the step
of the read, and the processor pauses before it (DEBUG.md §7).

## The registers while the program runs

Until 2026-10-30, DEBUG.md §6 left R0–R15 not defined while the program
ran. The emulator returned the current values, and the cores' debug link
the copy of the last pause or halt, however old. An on-board debugger
that polls R15 to show where a program spins saw it stand still (#85).
Now the link returns the core's registers of the cycle of the read, and
§6 says a system should.

## The debug link's side port

Until 2026-10-30, the debug link had one client, the host on the byte
streams. NiceMonMEGA65's on-board debugger first spoke the packets of
DEBUG.md §2 into the line, which took the line from the host while it was
up (#86). The side port gives it word accesses instead. p_rx and p_tx
used to raise their request for one cycle, which p_acc took at once, as
nothing else could be busy then. A word of the host now waits until p_acc
takes it, and p_acc checks at every word that it may reach the memory,
since the side client may start the program between two words of a
host's packet.

## The emulator's window

Until 2026-10-30, the emulator showed the character screen only at the
end of a run, with `--screen` or `--color`, and its console input was a
`std.Io.Reader`: a read had a byte, or the end of the input, and waited
for one of them. The window of `--window` came with
[#83](https://github.com/MJoergen/nice_cpu/issues/83), and with it a read
that can have no byte, as a board's: `cpu.input` became an `Input`, whose
`next()` gives a byte, none, or the end, and in the window a console read
returns 0 while no byte waits. The bytes of the keys and the cursor words
of DEVICES.md §1 were NiceMonMEGA65's own before; the specification took
them over so that a program runs the same in the window and on the board.

## The link's address

Until 2026-10-30, `niceemu --link` served the debug link on 127.0.0.1
only, so a host on another computer could not connect, and the way around
was a port forwarded over SSH
([#84](https://github.com/MJoergen/nice_cpu/issues/84)). `--link
ADDR:PORT` serves it on another address since. `--link PORT` still serves
it on 127.0.0.1.

## The registers from the host

Until 2026-11-01, debug link version 5, R0–R15 were read only, and the
only way to change the processor's state from the host was the memory. A
host could fake a register write by patching the words at the PC with a
`MOVE`, stepping, and restoring them, which took two steps, counted in
the counters, let the timer raise a request between them, cleared the
state after an `RTI`, and failed where the code is in a ROM. Version 6
writes R1–R15 while the processor is paused (#102), in the core, with
the rules of a register-direct write (DEBUG.md §6).

## Flow control on the link

Until 2026-11-02, a console byte that found the program's input buffer
full was lost at once, with `o`, on every transport. The tools paced
their bytes by the free-space register, but a plain client over TCP could
not. A paste of 371 KB into NiceMonMEGA65's monitor over Ethernet sent
1584 `o` notices, while the same paste over the UART lost nothing (#110).
Since then, a byte on a transport with flow control waits up to 50 ms for
room. The wait is per stall, not per byte: after the `o`, the bytes are
lost at once until the buffer has room, so a stuck program delays a host's
packets by 50 ms once, not by 50 ms for every byte queued ahead of them.
Version 6 was not tagged yet, so the change rode on it.

## The emulator's microsecond counter

Until 2026-11-02, the emulator's microsecond counter counted one
microsecond per step, as its cycle counter counts one cycle, and only
`--window`, which paces the run to one step per microsecond, made it keep
real time. Without the window, a program that waited 150000 microseconds
on it, as the game tick of the demo of #91 does, waited 3 ms. Since then
it counts the host's monotonic time while the processor runs (#114), and
`--step-time` keeps the old count for tests worked out by hand. It came
out of asking whether niceemu could count the pipelined core's cycles:
`bench/pipecycles.py` models them to 0.02% offline, and moving the model
into the emulator was judged not worth it.

## The window's pace

Until 2026-11-02, `--window` paced the run to one step per microsecond,
so that the microsecond counter, which then counted steps, kept real
time, and the screen changed at about the speed of a board. Once the
counter kept the host's time (#114), the pace only slowed every program
in the window to 1 MHz, and a program that polled the keyboard kept a
host core busy at any pace. Since #116 the window runs as fast as the
host can, as without the window, and sleeps while a program polls the
console or `TIME_LO` in a loop. `--speed N` keeps the pace for a program
that keeps time by the timer or by counting steps.

Until `V3.3`, any two idle reads within 1000 steps of each other meant a
wait loop, reads of `TIME_LO` and the frame counter as well as console
reads. A program that read a counter in the course of its work, as
NiceMonMEGA65's BASIC reads the frame counter before each statement for
`ON FRAME GOSUB`, then waited up to a millisecond at each read: 20000
reads 204 steps apart took 35 s in the window, where 0.06 s without it.
Since #236 two reads of the counters mean a wait loop only within 64
steps of each other, and the console keeps its 1000.

## The runtime's vectors

Until 2026-11-06, `lib.nasm` held `___wasm_trap_vector` and
`___putc_vector`, and `start_wasm_trap.nasm` and
`start_wasm_trap_mon.nasm` stored `___trap_report` in the trap vector
with an instruction of their own. For a module whose code runs from a
ROM (#138), the runtime library may hold no word that is written, so the
two vectors moved to the start-up files, and the trap report's start-up
files start the vector with `___trap_report` instead.

## The debugger

Until 2026-11-06, the one full client of the debug link was
NiceMonMEGA65's `tools/mon.py`, with its `nicelink.py`, which found
`nicedis.py` in its `nice_cpu` submodule. A change to DEBUG.md or to
`niceemu --link` here could break it unseen, until the board moved its
submodule. With #134 the generic part moved here, to `debugger/`:
`mon.py` became `nicedbg.py`, and `nicelink.py` and `nicebin.py` keep the
link, the files, and the loader. The board keeps its Ethernet and
simulation transports and the checks of its memory, and passes them to
these as hooks.

## The wait for an interrupt

Until 2026-11-08, control command 3, `0x0C600000`, was reserved, and a
program that executed it halted with reason 2. `HALT` stopped for good,
so a program that waited for an interrupt spun in a loop, and kept a
host core busy in the emulator. With #133 the command is `WAIT` (ISA
§7.5), and the debug link is version 7, with bit 6 of the control
register. The tests that used `0x0C600000` as a reserved word use
`0x0C800000`, command 4, instead. `WAIT` became a mnemonic, so the labels
`WAIT` of the slides' `irq.nasm` and of the demo, and `wait` of the
emulator's `test/udp.py`, were renamed.

## The hidden state on the link

Until 2026-11-08, the hidden state of ISA §1.4 could not be read over
the debug link, but for the wait in bit 6 and the halt in bit 1. A host
that stopped inside an interrupt routine could not tell that it was in
one, nor where its `RTI` would return. #65 asked for it, and #102 and
NiceMonMEGA65#22 left it for a new major, as the link's 32 words had
one left. With #109, the link's registers grew down to `0xFFFFFFD0`
instead, into words that DEVICES.md reserved for I/O and no system used,
so no host had to move. The version is still 7, which had not been
tagged: `saved_pc` and `saved_sr` at `0xFFFFFFD0` and `0xFFFFFFD1`,
`in_service` and `after_rti` in bits 7 and 8, and the pending NMI and
IRQ in bits 9 and 10 of the control register. The rest of the 16 words
is for watchpoints (#146) and a step counter (#147). A bank select at
`0xFFFFFFF7`, which would have kept to the letter of DEBUG.md §9, was
decided against: there is no lock between the host and a client in the
system, and on a UART no connection resets the bank for a new host.

## Watchpoints

Until 2026-11-08, a host could stop a program only before an
instruction, at a breakpoint. #146 added watchpoints, a stop at a data
access to an address. They went into version 7 of the link, which had
not been tagged, in the words that #109 had left free. A stop before the
access was weighed and dropped: in the pipelined core it would have put
the compare on PREPARE's address path, which sets the core's clock. A
stop after the step needs no exemption after a go on, and the host sees
the value written. The address of the hit, `0xFFFFFFD6`, makes up for R15,
which has moved on by then.

Until 2026-11-30, a store of the pipelined core that found DBUS's store
register full checked its watchpoints in each cycle it waited there. A
hit set `wch_any`, and the core paused at the next step boundary, which
came before the store, and dropped it. The core stopped once before
the store and once after it, where the emulator stops once. The store
waits for room before it begins since then
([Stores into the I/O range](#stores-into-the-io-range)). No test had
two stores in a row with a watchpoint on the second.

## An NMI from the link

Until 2026-11-10, nothing raised an NMI but the test options, `--nmi`
of the emulator and the injected requests of `tb_core`. Both cores had
the NMI port, and NiceMonMEGA65 tied it off. #131 weighed three
sources: a request from the debug link, a button, and a watchdog. The
link's came first, in version 8, as the register `0xFFFFFFD7`. A new
request tag was decided against: the link has only `R` and `W`, and does
its run control through registers, which an older system ignores. The
button and the watchdog are #157. A second source needs a merge that
keeps the NMI vector stable until the core takes it, as the cores ask
of NMI, though a4da0a9 relaxed this for IRQ.

## DEVICES.md

Until 2026-11-13, `doc/DEVICES.md` was `doc/SYSTEM.md`. NiceMonMEGA65
has a `doc/SYSTEM.md` of its own, the board's address map and devices,
and links to both, so it had to say "nice_cpu's SYSTEM.md" each time
(#166, MJoergen/NiceMonMEGA65#130). The sections kept their numbers. The
release notes, the reviews, and this file name it DEVICES.md for every
date, also where the tags of that date have SYSTEM.md.

## The float conversions of `printf`

When `printf` gained the float conversions, musl's `fmt_fp`, every
program that called it grew by 3085 words: `printf` with `%d` alone went
from 4124 words to 7209. A small program, such as one under a monitor,
then wrote its own formatter of integers and strings. On 2026-11-14, the
i family, `iprintf` and its relatives, gave it `printf` without them, in
4246 words, and `printf` with `%d` alone became 7298 (#173). Since a
call is one word (#192), they are 3481 and 6059, and `sscanf` and
`siscanf` with `%d` alone 7000 and 3516, where they were 8816 and 4374.
The README had these sizes and those of the math functions without the
programs that measured them, until `bench/libc/` and `make words` gave
them (#205). The math functions' steps were measured on 2026-11-16 with
a program that was not kept, and `make mathsteps` gives them since.

## A program for the FPU on a system without it

From V2.2, nicebuild joined `float_fpu.nasm` to a program that uses
floats, so the program needed the FPU of DEVICES.md §11. On a system
without it, such as NiceMonMEGA65, the program read what the system had
at `0xFFFFFF88`–`0xFFFFFF8F`, computed wrong results, and halted with
`HALT` and exit status 0. On 2026-11-14, `___wasm_start` began to check
for the FPU and trap with code 9 when it finds none, and nicewasm gained
`--no-fpu` to leave the check out (#179).

## Spaces in an operand

Until 2026-11-14, operands were separated by whitespace or by one comma,
as in `NICE.pm`, and both could separate the operands of one line, as in
`ADD R1 R2, R3`. So an operand had no spaces: `MOVE R1, a + b` had
four operands, and `N .EQU 2 + 3` was an error. Then a line with a comma
began to separate its operands with commas only, and an instruction or
directive with one operand to take all of its words, so that a sum or a
difference may have spaces. `ADD R1 R2, R3` became an error, and
`.DAT 1 +5, 3` two words, 6 and 3, not three (#174).

## The float conversions of `scanf`

Every program that called `scanf` or one of its relatives got its float
conversions, and with them the float library, also when it read only
integers and strings: `sscanf` with `%d` alone was 9103 words, and the
float library 289 more with the FPU and 6578 without. On 2026-11-14, the
i family, `iscanf` and its relatives, gave it `scanf` without them, in
4307 words and without the float library, and `sscanf` with `%d` alone
became 9190 (#177).

## The names of the screen's colors

Until 2026-11-14, each program gave the colors of the screen as numbers
and named them anew: the demo had `BAR`, `TEXT`, and five more as hex
words, and `nice.h` had only `NICE_SCREEN_BLANK`. NiceMonMEGA65 named
13 of them for its monitor, as `MON_FG_*` and `MON_BG_*`. Then the
runtime named 15 colors in `colors.nasm`, `nice.h`, `nice.zig`, and
`nice.rs`, and the demo joined `colors.nasm` for its seven (#175).

## The line ends of the console input

Until 2026-11-15, the runtime's line reading ended a line only at LF:
`readLine`, `read_line`, and `fgets`. `readLine` and `read_line` dropped
a CR just before the LF, and kept a lone one in the line, and `fgetc`
returned the bytes as they came. The Enter key sends CR in the
emulator's window and on a board, so a program there never saw a line
end, and nicedbg's console sent LF for it, by the terminal's `ICRNL`,
until the same day (#189). Then a CR and a CR LF ended a line too, and
`fgetc` returned both as `'\n'` (#191).

## The float benchmark in software

Until 2026-11-15, `bench/float.c` could be joined with the float library
in software (The size and speed of translated code, above), and until
2026-11-13 it always was. With the translator and float library of V1.8,
the emulator gave:

    phase      instructions       cycles  result
    convert         361670       361698  97943df8  ok
    dot32            24866        24894  c0c723f7  ok
    dot64            62211        62239  ba3319ea  ok
    mandel          677081       677109  4c25faf9  ok
    norm            124005       124033  7703cd00  ok
    total          1249833      1249973

`make cycles` estimated 2301198 cycles on the pipelined core, and
`make core CORE_PROGRAMS=float` measured 2301987 there, 1.84 per
instruction, more than the 1.42 of `bench.c`, because the float
routines branched often. `make profile` charged the instructions of the
whole run to the routines of the float library:

| Routine | Share |
|---|---|
| `___subsf3`, which `___addsf3` calls | 25% |
| `___divdf3` | 16% |
| `___mulsf3` | 15% |
| `__clz` | 8% |
| `___divsf3` | 7% |
| the comparisons `___gesf2` and `___lesf2` | 6% |
| `___sqrtsf` | 3% |

The rest were the f64 multiply and add, the conversions, `__mul64`,
the start-up code, and the phases' own loops.

The changes of issue [#129](https://github.com/MJoergen/nice_cpu/issues/129)
followed in V1.9, each with the figures of the whole program after it:

| Change | Instructions | Cycles by `make cycles` |
|---|---|---|
| none, V1.8 | 1249833 | 2301198 |
| `__clz` searches by halves, in 19 steps rather than up to 100 | 1175454 (−6.0%) | 2017960 (−12.3%) |
| and the f32 quotient is one u64 divide, not 26 steps of a loop | 1116682 (−10.7%) | 1957917 (−14.9%) |
| and `__clz`, `__ctz`, and `__popcnt` read the math unit, in 3 steps | 1095649 (−12.3%) | 1957336 (−14.9%) |
| and the f32 square root reads `ISQRT64` of the math unit | 1058329 (−15.3%) | 1916828 (−16.7%) |

On the pipelined core the program then took 1917617 cycles, 1.81 per
instruction, from 2301987 in V1.8 (−16.7%). A read of a bit count waits
for the math unit's multiplier count, two cycles, and the bus passes to
the math unit and back to RAM a cycle late, so on the pipelined core the
bit counts saved most of their steps but few of their cycles.

With the FPU (#161), the program shrank from 16890 words to 10356, and
to 10550 when the float library got the functions of `math.h`. It ran
180304 instructions, 5.9 times fewer than with the float library in
software, and took 617442 cycles on the pipelined core, 3.1 times fewer
than the 1902079 that it took in V2.2 with that library.

## The RAM that the demo tests

Until 2026-11-18, the demo's F11 tested the 12288 words from `0xB000` to
`0xDFFF`, below a monitor's stack at `0xFFFFF000`, which is RAM word
`0xF000` on a board with 64K words. When NiceMonMEGA65 moved BASIC's RAM
below its variables, the stack started lower, and with 4K words of it at
`0xFFFFE000`, F11 would have overwritten the stack's first word. Then F11
tested the 8192 words up to `0xCFFF`, which leave 12K to a monitor
(#195).

## The time of `tb_fpu`

Until 2026-11-18, `tb_fpu` replayed all of the FPU's 55861 vectors in one
run, which took 10 minutes in GHDL, about half of `make -C hdl test`'s
19 on 20 CPUs. Then the lines were dealt out to 8 shares that run in
parallel, which took 86 seconds together (#193).

## The load of `make test`

Until 2026-11-18, `make -C hdl test` ran one target per CPU, and each
interrupt sweep among them ran a pool of one simulation per CPU of its
own, as `make programs` did: the load average of a machine with 20 CPUs
reached about 100. Then the sweeps and `make programs` took a token from
make's jobserver for each simulation (#197).

## The rounding of `DIGITS`

Until 2026-11-18, `DIGITS n` took D as `NEAREST` of `SCALE10` of |X| by
n − 1 − e. `SCALE10` rounded the scaled value to a binary64 value
first, onto or across a halfway point, and `NEAREST` then rounded that
the wrong way: about 1% of the values had another last digit than C's
`%.*e`, such as -41610939429.713 for -41610939429.7131 with 15 digits.
Then D rounded once, from the exact product or from `SCALE10`'s pair
(#200).

## The rows of the screen

Until 2026-11-21, the emulator's character screen was 25 rows of 80
words, `0xFFFF0000` to `0xFFFF07CF`, in a window of 1280×800, and its
chunky mode 160×100 pixels, to `0xFFFF3E7F`. The demo's typewriter
had 15 rows. Then the screen grew to 28 rows and 160×112 pixels, so
that on NiceMonMEGA65 the 28 rows and the debugger's strip of 4 fill
the 1024 lines of its display. With `-2004` it keeps the 25 rows,
whose screen at `0x400` would grow into the code (#203).

Until 2026-12-01, the screen was those 28 rows, `0xFFFF0000` to
`0xFFFF08BF`, in a window of 1280×896, and the chunky mode 160×112
pixels, to `0xFFFF45FF`. The demo's typewriter had 18 rows. Then the
screen grew to 32 rows and 160×128 pixels, which fill the 1280×1024 of
NiceMonMEGA65's display, and its debugger's strip goes over 4 of them
while it is up. The window, now taller than a display of 1080 lines
with a task bar has room for, opens scaled down to fit one too small,
and scales with `SDL_SCALEMODE_PIXELART` instead of
`SDL_SCALEMODE_NEAREST`, which drew the strokes of the characters in
uneven widths at a scale below 1 (#229).

Until 2026-12-01, `0xFFFFFF10` was a reserved word, ordinary memory in
the emulator, and all 16 words `0xFFFFFF10`–`0xFFFFFF1F` were kept for
video. Then the first of them became the frame counter, read-only, for
the bitmap mode and the sprites of V3.2 (#227). With `--window
--step-time`, a loop that polled `TIME_LO` slept a millisecond at each
poll, though its time passed only with the steps, so that a wait of
16667 µs took some 4 s; from then on such a loop does not sleep.

Until 2026-12-01, the screen's mode word had two modes, and a write of
2 wrote 0, the text, and `0xFFFD2000`–`0xFFFD20FF` were ordinary
memory. Then mode 2 became the bitmap mode of 320×256 pixels, with its
palette of 24-bit colors there, the first colors of the devices that
are not of 12 bits (#227).

Until 2026-12-02, a write of a mode with bit 8 set to the mode word
wrote 0, and `0xFFFD0000`–`0xFFFD1FFF` and `0xFFFD4000`–`0xFFFD7FFF`
were ordinary memory, reserved for video. Then bit 8 came to show the
128 sprites of DEVICES.md §13, whose positions, control words,
palettes, and bitmaps are there (#226).

Until 2026-12-02, `0xFFFC0000`–`0xFFFC00FF` were ordinary memory in the
emulator, and a program saw the keys only as the bytes of the console,
with no key up. Then the words became a block for input, with the
bitmap of the keys held down and its signature in the first 9 (#233).

Until 2026-12-28, the screen's mode word had three modes, and a write of
3 wrote 0, the text. The screen's words ended at `0xFFFF4FFF`, and
`0xFFFF5000`–`0xFFFF9FFF` were ordinary memory below the runtime's
stack. Then mode 3 became the high-resolution mode of 640×512 pixels
with 16 colors, whose picture ends there (#259).

Until 2027-01-01, a write of a mode with bit 10 set to the mode word
wrote 0, the high-resolution mode had 16 colors for the whole picture,
and `0xFFFD3000`–`0xFFFD31FF` were ordinary memory, reserved for video.
Then bit 10 came to give each row a palette of its own, by the table
there (#266). `0xFFFC0009`–`0xFFFC00FF` were ordinary memory in the
emulator, reserved for input. Then the joysticks and their signature
came to `0xFFFC0010`–`0xFFFC0012` (#268).

## The codes 0x80 to 0x9F of the character ROM

Until 2026-11-23, the character ROM had blank glyphs at `0x80` to
`0x9F`, as Spleen has no glyphs for the C1 control codes of ISO 8859-1.
A program that wanted a block or an arrow copied the ROM into the font
RAM and drew its own. Then `0x80` to `0x99` got the blocks U+2580 to
U+258F and the arrows U+2190 to U+2199, each at the low byte of its
code point, so that a program finds them in the ROM (#204).

## The interrupts

Until `V3.0`, NICE had interrupts, as QNICE has: a maskable request
(IRQ), a non-maskable one (NMI), and the software interrupt `INT n`. An
entry saved PC and SR in hidden registers, set I (SR bit 31), and jumped
through a vector table of 256 words at VBASE·256, with VBASE in SR bits
23..0. `RTI` returned, and IRQs were taken only while E (SR bit 30) was
1. `WAIT` (#133, `V2.0`) waited for a request. The control commands 1,
2, and 3 were `RTI`, `INT`, and `WAIT`. The emulator and the cores had a
timer that raised IRQ, and from `V2.1` a receive interrupt of the
console (#153), and the debug link raised an NMI from its version 8.

The removal was decided on 2026-11-15 (#162), and landed on 2026-11-22,
for `V3.0`. Nothing needed them:
the runtime, the C library, the translator's output, nice_chess, and the
monitor of NiceMonMEGA65 all polled, the board keeps its input in
buffers and its TCP engine in hardware, and its debugger breaks into a
hung program through the debug link. Only the tests, the demo's timer
routine, and an example of the slides used them. The removal saved
about 400 LUTs of the pipelined core, 5%, and 80 to 100 registers, as
measured at `V2.1`, and the interrupt sweeps of the tests. SR bits 31,
30, and 23..0 stayed, as storage named F1, F0, and U, so that the
conditions `?F1` and `?F0` keep their use, and the assembler takes
`?I`, `?E`, and `?M` for them. The debug link went to version `0x10`,
a new major, without the saved PC and SR, the NMI request, bits 6 to
10 of its control register, and the halt reasons 3, for `INT` inside an
interrupt routine, and 4, for `RTI` outside one. The interrupt counter
of the performance counters went too.

## Jumps and calls in one word

Until `V3.0`, a jump to a label was two words, `MOVE PC, label` or
`ADD PC, PC, offset`, with the target in a constant word, and a call
was two instructions in four words, `ADD @--SP, 2, PC` and
`MOVE PC, label`. The assembler wrote them for `JMP`, `JMPR`, and
`CALL`.

A census of the monitor of NiceMonMEGA65 on 2026-11-16, 23570 words,
found that its calls, jumps, and returns took 36% of its code, and that
1698 of the 4217 constant words of its hand-written part belonged to a
jump or a call (#192). So `V3.0` added `JMP`, `JMPR`, and `CALL` as
control commands 4, 5, and 6, one word each, with a signed distance of
21 bits in the instruction word. These commands were always reserved.
The commands 1, 2, and 3, which the interrupts left free, stay reserved,
so that a binary from before `V3.0` with `RTI`, `INT`, or `WAIT` halts
there, where it would otherwise jump or call. A binary from before without them
runs unchanged, as the long forms are ordinary instructions, and a
binary of `V3.0` halts at its first jump or call of one word on an
emulator or a core from before. `JMPR` stayed apart from `JMP` because
the pipelined core predicts a backward `JMPR` with a condition, and
`hand.nasm` lost 10% of its speed without the choice. The call pushes through R13, the
first meaning that R13 has in the hardware.

A prototype measured the gain before the change: 17% to 20% fewer words
in every translated program, and 19.7% in the monitor, with a few dozen
LUTs more, the same 100 MHz, and the same cycles to within the
alignment of the jump targets. The assembler always writes the short
form for an address, as the size of a statement depends only on its
operand modes, and a target out of reach is an error. Nothing measured
came near the reach of a million words: the farthest call was 41611
words, in CoreMark.

On the pipelined core, `bench.c` took 2351494 cycles before the change
and 2341190 after, 0.4% fewer, and `hand.nasm` 1252613 and 1247655,
0.4% fewer. Dhrystone took 2278 cycles a run on it before and 2253
after, and CoreMark 1078661 cycles an iteration before and 1068822
after. The 2002 cycles that reads of `hand.nasm` waited for an older
micro-operation went to 0.

## The FPU's timing

Until 2026-11-26, one run of `make timing UNIT=fpu` was the measure of
the FPU's own paths, and the FPU took the start of a function from a
decode of the function's number. `make timing-spread UNIT=fpu` then
built the FPU of `V3.0` with its functions in seven orders in the ROM,
which changes nothing that it does. The least, the median, and the most
of its slack on the MEGA65 were 0.424, 0.839, and 1.342 ns in the
`default` flow, and 0.274, 0.494, and 0.934 ns in the `timing` flow: the
order of the functions alone moved the slack by nearly a nanosecond, and
the order that `make timing` builds was the worst of the seven in the
`default` flow. With the start in a register (#194), the three were
0.565, 0.827, and 1.029 ns, and 0.573, 0.935, and 1.114 ns.

The worst paths were then the reads of `FPU_STATUS`, `FPU_REL`, and
`FPU_X_S`, which addressed the stack's distributed RAM with its top.
After the faster steps of #164 they left 0.579 and 0.739 ns at the
least, with medians of 1.015 and 0.878 ns. X and Y then became registers
that follow each change of the stack (#211), with 0.816 and 0.854 ns at
the least and medians of 1.018 and 0.913 ns. The reduction of a huge
argument of `SIN`, `COS`, and `TAN` (#185) left the medians at 1.026 and
0.879 ns.

## Stores into the I/O range

Until 2026-11-29, a store of the pipelined core into the I/O range
retired only when the bus accepted it, a cycle after it went into DBUS's
store register at the earliest, and WRITE held it until then. The rule
had two reasons. The timer counted steps, and had to see a store in the
cycle of its step. And the trace writer printed a byte of the console
before the line of its step, so its contract wanted the store on the bus
no later than the report. A store into the math unit that retires as it
goes into the register was tried on 2026-10-23 and reverted, as too
little for a special case of the I/O range. A read that loads right
after such a store (#210) was decided against too, for the decode of the
store's address that it needed in PREPARE.

The timer went with the interrupts in `V3.0`, and no device was left
that needed the rule
([review/seventeenth-repository-review.md](review/seventeenth-repository-review.md)
§1.1). Now every store retires as it goes into the register, WRITE has
no state for a store that waits, and the trace writer holds the line of
a step that stored to the console until its byte has come.

On the pipelined core, `bench.c` took 2341190 cycles before the change
and 2333026 after, 0.35% fewer, `hand.nasm` 1247655 and 1246245, 0.11%
fewer, `float.c` 577066 and 558644, 3.2% fewer, and `float.c` with
`--inline-fpu` 331137 and 315206, 4.8% fewer. Dhrystone took 2253 cycles
a run before and 2251 after, and CoreMark 1068822 cycles an iteration
before and 1059426 after. The median slack of the core over the seven
variants of `make timing-spread` on the MEGA65 was 0.255 ns before and
0.434 ns after. The core grew, though it lost logic: at the median of
the seven it took 7090 LUTs and 3212 registers before, and 7503 and
3209 after. The two variants without watchpoints grew by 129 and 157
LUTs, and the five with them by 349 to 418.

The table of the spread in hdl/README.md was of the core of `V3.0`
until then, of 2026-11-25. In the `default` flow the core had −0.005,
0.255, and 0.434 ns, the least, the median, and the most, the inputs
1.741, 2.379, and 2.996 ns, and the outputs 0.709, 2.246, and 2.597 ns.
In the `timing` flow they had 0.079, 0.165, and 0.551 ns, 1.463, 2.143,
and 2.735 ns, and 1.290, 2.251, and 2.770 ns. Four of the seven
variants met the budget in each flow.

A store that found DBUS's register full began in WRITE, and its
register writes were undone until the register had room. Since
2026-11-30 it waits before it begins (#225), which also ends a stop
before the store at a watchpoint ([Watchpoints](#watchpoints)). The
same function written that way takes 7179 LUTs at the median, 89 more
than before the retire, where the code before took 7521. Vivado
decomposed the next values of the registers otherwise: the old code
with `busy` never set, which Vivado removes as a constant, was as
small as before the retire, so the logic did not need the LUTs.
Before #225, the table of the spread had 0.041, 0.394, and 0.534 ns for
the core in the `default` flow, the inputs 2.157, 2.610, and 3.084 ns,
and the outputs 2.430, 2.968, and 3.295 ns. In the `timing` flow they
had 0.079, 0.183, and 0.386 ns, 1.373, 2.105, and 2.616 ns, and 2.271,
2.645, and 3.368 ns, and six of the seven variants met the budget,
where five do after it.

The cycle model's averages for the FPU, 16 and 72 cycles, gave `float.c`
within 0.3% of the core before the change, and within 0.8% with
`--inline-fpu`. Two errors canceled there: the model was 12% under the
core in the phase `convert` and 7% over it in `mandel`. After the change
it is 0.4% over the core for `float.c`, and 3.6% under it with
`--inline-fpu`: 13.5% under in `convert`, and 0.3% over in `mandel`.

## A store that changes the memory map

Until `V3.2`, ISA.md §8.2 left undefined which words ran after a store
that changed what memory an address reached, as it does for a store
through another address. NiceMonMEGA65 found the case with its register
at `0xFFFFFF9D`, which hides its ROM (MJoergen/NiceMonMEGA65#177): on
the pipelined core, a `CALL` into the RAM right after the write ran the
ROM's word there, which DECODE had fetched early. Its rule was six
instructions between the write and a jump to the words, a figure from
a test. #228 made the rule exact, with the generics `G_MAP_BASE` and
`G_MAP_MASK`. A bound in MICROARCH.md, an input that flushes on the
acknowledge of the store, and a flush after every store to the I/O
range were decided against there. NiceMonMEGA65 dropped the register in
its `V4.0`, where a program is at `0x40000` with the ROM shown
(MJoergen/NiceMonMEGA65#238).

The first try compared the store's address after its mux, as the
compares of fetched code do. It cost the median of the outputs over the
seven variants of `make timing-spread` 1.1 ns in the `default` flow, at
`instret_o`, from 3.014 to 1.907 ns, and the core 0.2 ns, from 0.312 to
0.109 ns, and only 2 of the 7 variants met the budget. A compare on each
register that the address may come from left the outputs at 3.054 ns.

The table of the spread in hdl/README.md was of the core without the
map register until then, of 2026-11-30. In the `default` flow the core
had 0.109, 0.312, and 0.564 ns, the least, the median, and the most, the
inputs 2.164, 2.597, and 3.252 ns, and the outputs 2.416, 3.014, and
3.353 ns, and all 7 variants met the budget. In the `timing` flow they
had 0.070, 0.271, and 0.419 ns, 1.859, 2.154, and 2.539 ns, and 1.945,
2.453, and 3.021 ns, and 5 of 7 met it. The core took 7179 LUTs and
3208 registers at the median of the `default` flow, and 7178 and 3212
with the register.

`make timing` and `make timing-spread` built the core with the register
until 2027-01-01, a core that the board no longer built since its
`V4.0`. Then they left it out, and `MAP=1` came to put it back (#265).
With it, on 2026-12-14, 2 of the 7 variants missed the clock in the
`default` flow, and 5 of 7 met the budget in each flow, and the same
build gave the same figures on 2027-01-01. Without it all 7 meet the
budget in both. hdl/README.md has both tables. The budget stayed, as
the gain was not clearly more than the spread.

## The steps of the FPU's functions

Until 2026-12-03, the programs of `emulator/test/fpu_seq.py` tested in
the order of their C code, and its compiler wrote the steps of each
statement as it stood (#164). `HYPOT` took the larger and the smaller
operand with `MAX` and `MIN`, and tested for an infinity, for a zero,
and for exponents more than 64 apart, with two `GETEXP`, before it
looked at the range of the operands; it then multiplied its result by
its scale also where that was 1. `SIN`, `COS`, and `TAN` took |X| again
for each of their tests, and their reduction by π/2 tested its ranges
one after the other. Of two operands, the compiler pushed the one that
needs more of the stack first, and exchanged them with `SWAP` for `SUB`,
`DIV`, and a comparison; it compared with 0 by a constant and `CMP`; a
function that ended in a call copied the result down twice, once for the
callee and once for itself; and the results of `XMUL` were copied to
their variables.

The ROM held 7530 steps, where 7214 now, and 252 constants, where 250,
and the frame of `TAN` took 14 values above its operand, where 13. A
call took these cycles on the FPU of the cores, from its request to the
ACK of the read of `FPU_STATUS` after it, the mean of 24 calls: of an X
from −10 to 10 for `SIN`, `COS`, `TAN`, `EXP`, and `POW2`, from −1 to 1
for `ASIN` and `ACOS`, and of operands from 2^−10 to 2^10 for the
others, a few binades apart for `HYPOT`.

| Function | Before | After | |
|---|---|---|---|
| `SIN` | 869 | 765 | −12% |
| `COS` | 878 | 768 | −12% |
| `TAN` | 1152 | 1045 | −9% |
| `ASIN` | 748 | 742 | −1% |
| `ACOS` | 702 | 697 | −1% |
| `ATAN` | 688 | 680 | −1% |
| `ATAN2` | 1010 | 989 | −2% |
| `LN` | 736 | 717 | −3% |
| `LOG2` | 951 | 941 | −1% |
| `LOG10` | 1012 | 1003 | −1% |
| `EXP` | 676 | 658 | −3% |
| `POW2` | 910 | 884 | −3% |
| `POW` | 2525 | 2456 | −3% |
| `HYPOT` | 425 | 301 | −29% |

The most cycles of each in `tb_fpu` were 5721 for `SIN`, 5798 for `COS`,
6108 for `TAN`, 992 for `ASIN`, 856 for `ACOS`, 840 for `ATAN`, 1194 for
`ATAN2`, 818 for `LN`, 1009 for `LOG2`, 1069 for `LOG10`, 739 for `EXP`,
939 for `POW2`, 2674 for `POW`, and 498 for `HYPOT`. With the steps as
they were, the medians of `make timing-spread UNIT=fpu` were 1.026 ns in
the `default` flow and 0.879 ns in the `timing` flow, as the section on
the FPU's timing says.

## The cycles of a step of the FPU

Until 2026-12-03, a step of a function that is a command ran the states
of that command as a write to `FPU_CMD` does (#164): one state checked
its word and popped its operands, and the next started the arithmetic
unit. The unit took two cycles to unpack its operands, also where none
was subnormal, passed through the state that shifts a subnormal result
with every result, and gave DONE from a register, a cycle after its last
state. `XMUL` multiplied twice, for the product and again for its error.
`NEG`, `ABS`, `MIN`, `MAX`, and `CMP` formed their result in one cycle
and pushed it in the next. A step of `ADD`, `SUB`, or `MUL` took some 18
cycles, where some 13 after it, of `XMUL` some 39, where some 26, of
`SQRT` 67, where 62, of `CMP` 5, where 4, and of `NEG` and `ABS` 4,
where 3.

A call took these cycles, on the operands of the table above, with the
steps as they are now:

| Function | Before | After | |
|---|---|---|---|
| `SIN` | 765 | 607 | −21% |
| `COS` | 768 | 610 | −21% |
| `TAN` | 1045 | 822 | −21% |
| `ASIN` | 742 | 592 | −20% |
| `ACOS` | 697 | 557 | −20% |
| `ATAN` | 680 | 536 | −21% |
| `ATAN2` | 989 | 800 | −19% |
| `LN` | 717 | 570 | −20% |
| `LOG2` | 941 | 734 | −22% |
| `LOG10` | 1003 | 780 | −22% |
| `EXP` | 658 | 528 | −20% |
| `POW2` | 884 | 701 | −21% |
| `POW` | 2456 | 1925 | −22% |
| `HYPOT` | 301 | 244 | −19% |

The most cycles of each in `tb_fpu` were 5547 for `SIN`, 5621 for `COS`,
5936 for `TAN`, 980 for `ASIN`, 847 for `ACOS`, 830 for `ATAN`, 1167 for
`ATAN2`, 799 for `LN`, 1000 for `LOG2`, 1062 for `LOG10`, 719 for `EXP`,
913 for `POW2`, 2605 for `POW`, and 468 for `HYPOT`; and of the commands,
32 for `ADD`, `SUB`, and `MUL`, 68 for `XMUL`, 83 and 79 for `DIV` and
`SQRT`, 97 for `ISQRT`, 1175 for `SCALE10`, and 3182 for `DIGITS`.
`float.c` took 555477 cycles on the pipelined core, and 315206 with
`--inline-fpu`, and `pipecycles.py` counted 16 cycles for a command of
the FPU and 72 for a long one, which gave 557512 and 303799.

With the engine and the unit as they were, `make timing UNIT=fpu` left
+1.101 ns on the FPU's own paths in the `default` flow and +1.159 ns in
the `timing` flow. The seven runs of `make timing-spread UNIT=fpu` left
0.521, 1.033, and 1.101 ns, their least, median, and most, in the
`default` flow, and 0.772, 1.030, and 1.159 ns in the `timing` flow, and
4 of the 7 met the budget in each. The FPU took 10132 LUTs and 2920
registers, where 10760 and 2923 after it.

## One step of `DIV` and `SQRT` in a cycle

Until 2026-12-03, the FPU's arithmetic unit took one step of `DIV` or
`SQRT` in a cycle (#164): a bit of the quotient in each of 55 cycles,
and a bit of the root in each of 54. From its request to the ACK of the
read of `FPU_STATUS`, `DIV` took some 68 cycles, where some 41 now,
`SQRT` 67, where 40, and `ISQRT` 90, where 63 after it. `tb_fpu_unit`
ran twice, without the run of the format with an odd precision.

A call took these cycles, on the operands of the tables above:

| Function | Before | After | |
|---|---|---|---|
| `SIN` | 607 | 607 | |
| `COS` | 610 | 610 | |
| `TAN` | 822 | 810 | −1% |
| `ASIN` | 592 | 543 | −8% |
| `ACOS` | 557 | 513 | −8% |
| `ATAN` | 536 | 522 | −3% |
| `ATAN2` | 800 | 754 | −6% |
| `LN` | 570 | 543 | −5% |
| `LOG2` | 734 | 707 | −4% |
| `LOG10` | 780 | 753 | −3% |
| `EXP` | 528 | 501 | −5% |
| `POW2` | 701 | 674 | −4% |
| `POW` | 1925 | 1871 | −3% |
| `HYPOT` | 244 | 217 | −11% |

The most cycles of each in `tb_fpu` were 81 and 76 for `DIV` and `SQRT`,
91 for `ISQRT`, 4321 for `SIN`, 4382 for `COS`, 4625 for `TAN`, 791 for
`ASIN`, 687 for `ACOS`, 666 for `ATAN`, 949 for `ATAN2`, 635 for `LN`,
787 for `LOG2`, 834 for `LOG10`, 584 for `EXP`, 730 for `POW2`, 2053 for
`POW`, and 382 for `HYPOT`. `float.c` took 532231 cycles on the
pipelined core, and 289452 with `--inline-fpu`, and `pipecycles.py`
counted 69 cycles for a long command of the FPU, which gave 533407 and
276427.

With one step in a cycle, `make timing UNIT=fpu` left +1.071 ns on the
FPU's own paths in the `default` flow and +0.832 ns in the `timing`
flow. The seven runs of `make timing-spread UNIT=fpu` left 0.766, 0.971,
and 1.130 ns, their least, median, and most, in the `default` flow, and
0.631, 0.853, and 1.108 ns in the `timing` flow, and 2 and 1 of the 7
met the budget. The FPU took 10760 LUTs and 2923 registers, where 11088
and 2976 after it.

## One step of `FMOD` in a cycle

Until 2026-12-03, the FPU's arithmetic unit took one step of `FMOD` in a
cycle (#164), a step for each bit of the difference of the exponents,
with a comparison and a subtraction of its own. For a difference of d
bits the unit took some d + 8 cycles, where some d / 2 + 8 now: 16 for
8 bits, where 12, 54 for 47, where 31, and 2108 for the largest, 2098,
where 1060. From its request to the ACK of the read of `FPU_STATUS`,
the most of `FMOD` in `tb_fpu` was 2114 cycles, and its bound 2400. The
odd run of `tb_fpu_unit` had `DIV` and `SQRT` only, 131840 results.

With one step in a cycle, `make timing UNIT=fpu` left +0.498 ns on the
FPU's own paths in the `default` flow and +0.767 ns in the `timing`
flow. The seven runs of `make timing-spread UNIT=fpu` left 0.498, 0.852,
and 1.034 ns, their least, median, and most, in the `default` flow, and
0.765, 0.920, and 0.979 ns in the `timing` flow, and 2 and 0 of the 7
met the budget. The FPU took 11088 LUTs and 2976 registers, where 11055
and 2976 after it.

## The parity of jump targets

Until `V3.3`, each label of the code was at an even or an odd address
as the code before it fell. On the pipelined core, the first pair of
words that FETCH reads after a jump or a call to an odd address holds
one word of the code there, which costs a cycle when that code starts
with an instruction of two words. So the cycles of a program moved with
any change of the code before it, also one that changed no instruction
that runs. The release check of `V3.2` found it: `float.c` took 555477
cycles on the pipelined core, where `V3.1` took 558644, with the same
instructions. `lib.nasm` had grown by 155 words, so the 121 labels of
the float library after it had each moved from an even address to an
odd one, or back. One word more before a joined file moved the cycles
of Dhrystone by up to 1.5%, and those of the raycaster by up to 1.0%.

`V3.3` added `.ALIGN` to the assembler, and the runtime, nicewasm, and
the hand-written benchmarks put `.ALIGN 2` before each label that
nothing falls into and each label that a `JMPR` jumps back to (#234).
By the cycle model, the eight benchmark programs then took 0.2 to 1.6%
fewer cycles, 0.66% in the mean, where every jump at an even target at
no cost would have saved 0.4 to 2.0%, 1.0% in the mean. With one word
more before `lib.nasm` they took the same cycles. `.ALIGN 2` before
every label that a jump names instead cost `bench.c` 1.9% more cycles
on the core, as the padding ran where code falls into a label, and
before the entries alone it left the heads of loops to chance, so that
the raycaster with `RAY_FAST` took 0.95% more. On the multi-cycle core,
which takes the same cycles at either parity, `bench.c` took 0.16% more
cycles, for the padding that runs.

## The silence ahead of the sound

Until 2026-12-04, the window put 50 ms of silence ahead of the samples
of the sound when the stream to the device was empty. The device takes
the samples a buffer at a time, 2048 samples at 55930 Hz, 36.6 ms, on
SDL's disk driver. So the stream held some 2700 to 3000 samples before
the device took a buffer, and the samples could come only some 13 ms
late. `test_sound` of `test/window.py` failed at times (#237): the
stream ran empty once, after some 0.11 s, which is when the first
redraw comes, and the first redraw took 5.6 to 8.9 ms, more than the
later ones. With the first redraw held 40 ms longer, the stream ran
empty in each of 4 runs. Since then the silence is the device's buffer
and 50 ms, and 4 runs with the first redraw held 60 ms longer had no
gap. Of 12 runs with 50 ms and no redraw held, 11 also had a gap at
some 0.98 s, of which the cause was not found. The runs with the new
silence had none.

## Shifts of 16, 4, or 1 bit in the FPU

Until 2026-12-09, the FPU's arithmetic unit shifted its accumulator 16,
4, or 1 bit in a cycle (#164), so that a shifter was a row of 4:1
multiplexers, and a shift of k bits took up to 3 + 3 + 3 cycles for
k < 64. `ADD` and `SUB` had the larger operand in the accumulator and
shifted the smaller beside it. `1000000 + 1`, an alignment by 19 bits,
took 4 cycles for it: 12 cycles in the unit and 18 from its request to
the ACK of the read of `FPU_STATUS`, where 8 and 14 now. `ADD` took 14
to 23 cycles for exponents 0 to 63 bits apart, 18.5 in the mean, where
14 now at each distance. On a few values each, `ITOF` and `FTOI` took
16 to 20, where 13 and 12, `TRUNC`, `FLOOR`, and `NEAREST` 21 to 29,
where 18, `GETEXP` 20, where 14, `SCALE2` 29, where 22, and `ISQRT` 60
to 66, where 55. `DIV`, `SQRT`, and `FMOD` took what they take now, and
`MUL` and `XMUL` what they took after it, 18 and some 30.

A call took these cycles, on the operands of the tables above:

| Function | Before | After | |
|---|---|---|---|
| `SIN` | 607 | 541 | −11% |
| `COS` | 610 | 543 | −11% |
| `TAN` | 810 | 738 | −9% |
| `ASIN` | 543 | 510 | −6% |
| `ACOS` | 513 | 477 | −7% |
| `ATAN` | 522 | 479 | −8% |
| `ATAN2` | 754 | 700 | −7% |
| `LN` | 543 | 501 | −8% |
| `LOG2` | 707 | 648 | −8% |
| `LOG10` | 753 | 691 | −8% |
| `EXP` | 501 | 455 | −9% |
| `POW2` | 674 | 608 | −10% |
| `POW` | 1871 | 1741 | −7% |
| `HYPOT` | 217 | 208 | −4% |

The most cycles of each in `tb_fpu` were 19 to 24 for `ITOF`, `UTOF`,
`FTOI`, `FTOU`, `GETEXP`, and `GETMANT`, 31 for `ADD`, `SUB`, and `MUL`,
29 to 42 for `FLOOR`, `CEIL`, `TRUNC`, `NEAREST`, `ROUND`, `ROUND32`,
`FROMBCD`, and `SCALE2`, 52 to 54 for `AND`, `OR`, `XOR`, `NOT`, `SHL`,
and `SHR`, 54 and 49 for `DIV` and `SQRT`, 61 for `XMUL`, 64 for
`ISQRT`, 87 and 86 for `IDIV` and `MOD`, 984 for `SCALE10`, 2603 for
`DIGITS`, 4294 for `SIN`, 4355 for `COS`, 4571 for `TAN`, 710 for
`ASIN`, 606 for `ACOS`, 639 for `ATAN`, 895 for `ATAN2`, 608 for `LN`,
760 for `LOG2`, 807 for `LOG10`, 557 for `EXP`, 703 for `POW2`, 1999 for
`POW`, and 355 for `HYPOT`. `float.c` took 513776 cycles on the
pipelined core, and 279156 with `--inline-fpu`, and `pipecycles.py`
counted 13 cycles for a command of the FPU, which gave 514749 and
265920. The wide run of `tb_fpu_unit` had its random operands only.

With those shifts, `make timing UNIT=fpu` left +0.597 ns on the FPU's
own paths in the `default` flow and +0.739 ns in the `timing` flow. The
seven runs of `make timing-spread UNIT=fpu` left 0.289, 1.187, and
1.319 ns, their least, median, and most, in the `default` flow, and
0.404, 0.794, and 0.952 ns in the `timing` flow, and 4 and 0 of the 7
met the budget. The FPU took 11055 LUTs and 2976 registers, where 11035
and 2977 after it.

## Products of 17 bits in the FPU

Until 2026-12-09, the FPU's arithmetic unit multiplied by 17 bits of an
operand at a time (#164), the width of a DSP block's smaller input:
four products for the 53 bits of a significand, in 3 DSP blocks. It
formed the first product in the first cycle of the state that
multiplies, from a copy of the operand that it shifted down, and added
each product in the cycle after, five cycles for the four. `MUL` took
12 cycles in the unit and 18 from its request to the ACK of the read of
`FPU_STATUS`, where 9 and 15 now, a step of `MUL` in a function 13,
where 10, `XMUL` some 30 from its request, where some 27, and `DIGITS`
of 15 digits of 0.1 245, where 227.

A call took these cycles, on the operands of the tables above:

| Function | Before | After | |
|---|---|---|---|
| `SIN` | 541 | 501 | −7% |
| `COS` | 543 | 503 | −7% |
| `TAN` | 738 | 681 | −8% |
| `ASIN` | 510 | 469 | −8% |
| `ACOS` | 477 | 439 | −8% |
| `ATAN` | 479 | 437 | −9% |
| `ATAN2` | 700 | 658 | −6% |
| `LN` | 501 | 463 | −8% |
| `LOG2` | 648 | 595 | −8% |
| `LOG10` | 691 | 633 | −8% |
| `EXP` | 455 | 425 | −6% |
| `POW2` | 608 | 575 | −5% |
| `POW` | 1741 | 1627 | −7% |
| `HYPOT` | 208 | 199 | −4% |

The most cycles of each in `tb_fpu` were 30 for `MUL`, 53 for `XMUL`,
885 for `SCALE10`, 2366 for `DIGITS`, 3634 for `SIN`, 3676 for `COS`,
3931 for `TAN`, 668 for `ASIN`, 569 for `ACOS`, 556 for `ATAN`, 797 for
`ATAN2`, 559 for `LN`, 680 for `LOG2`, 722 for `LOG10`, 495 for `EXP`,
612 for `POW2`, 1836 for `POW`, and 339 for `HYPOT`. `float.c` took
507701 cycles on the pipelined core, and 270513 with `--inline-fpu`,
and `pipecycles.py` counted 12 cycles for a command of the FPU, which
gave 507098 and 257180. The small run of `tb_fpu_unit` multiplied 3
bits at a time, two steps for a product, and the wide run had no lines
for the multiplier beside its random operands.

With those products, `make timing UNIT=fpu` left +0.919 ns on the FPU's
own paths in the `default` flow and +0.798 ns in the `timing` flow. The
seven runs of `make timing-spread UNIT=fpu` left 0.919, 1.014, and
1.398 ns, their least, median, and most, in the `default` flow, and
0.707, 0.831, and 1.024 ns in the `timing` flow, and 4 and 1 of the 7
met the budget. The FPU took 11035 LUTs, 2977 registers, and 5 DSPs,
where 11029, 2949, and 8 now.

## The queue of Ethernet frames

Until V3.4, the queue of the port for Ethernet frames (DEVICES.md §7)
held 4 frames, on every system: a RAM of 4 slots of 512 words, a frame
in each from word 0 of its slot. A frame of 60 bytes used 16 words of
its 512. A frame that found 4 frames waiting was dropped and counted at
`rx_start_i`, and every frame to `FF:FF:FF:FF:FF:FF` that the station
did not serve went to the program. #250 made the same RAM 256 chunks
of 8 words, which hold 5 frames of the longest or 128 of the shortest,
and added bit 3 of `ETH_CSR`, which keeps out the broadcasts.
NiceMonMEGA65's monitor announced 4096 bytes of window over all its
connections, as 4 frames held no more.

## The SD card's buffer in one request

Until V3.4, a program and a host saw the SD card's buffer (DEVICES.md
§5) only 8 words at a time, through `SD_BUF0`–`SD_BUF7` and
`SD_CHUNK`, and `0xFFFFFFA7` read 0. A host read a sector over the
debug link with 35 requests and 2366 bytes. NiceMonMEGA65's R6 took
0.56 s a sector at 230400 baud with the FTDI chip's latency timer at
16 ms, and 0.135 s with it at 1 ms (#243), so its `make hwtest`, which
reads 989 sectors, spent 553 s and then 134 s in its SD card test. #244
made the buffer a block at `0xFFFB0000` too, which `SD_BUFFER` at
`0xFFFFFFA7` names, so a host reads a sector in 4 requests and 1184
bytes.

## The keys from the host

Until V3.4, a write of the debug link to the keys held down (DEVICES.md
§14) was ignored, as a program's is. The keys came only from the
keyboard, the window, or the schedule of `--keys`, so a test of
NiceMonMEGA65's game `tennis.bas` held its keys at fixed frames, which
moved with every change of the time that BASIC takes to start. #240 made
the host's write hold keys, so that a host that reads the game's state
can play it.

## `--input` with the link

Until V3.4, `--input` was an error with `--link`, and the console read of
a program under the link always waited for the host's bytes, or with
`--window` returned 0. So the BASIC of NiceMonMEGA65, which polls the
console while it runs a program, stopped when the typed text was used
up, and no host could follow a BASIC program without the window. #251
made `--input FILE` the input of each run that the link starts.

## The frames of an earlier run

Until V3.4, `niceemu --frames DIR` removed nothing from a DIR that was
there. Every run numbers its frames from `000000`, so the frames of an
earlier, longer run stayed after the new ones, and ffmpeg joined them to
the end of the new video. The README said to give each run a DIR of its
own. A DIR that could not be written was found at the first frame, and
not at all by a run of less than a frame, and the file of `--wav` could
not lie in a DIR that the run made. #242 made a run replace the frames in
DIR.

## The bits of a sprite's control word

Until V3.4, a sprite's control word (DEVICES.md §13.1) kept bits 31 and
6..0, the bit that shows the sprite and the number of its bitmap, and
bits 30..7 read 0. Every sprite was 32×32 pixels as its bitmap has
them, in front of the screen. The runtime's `nice_sprite_show` masked
its bitmap number to 7 bits, in 5 steps. #232 added bits 12..8, which
mirror a sprite, magnify it, and draw it behind the screen's
foreground, and the routine ORs its number in unmasked, in 4 steps.

Until V3.5, bit 13 read 0 too, and every sprite had 4 bits a pixel, with
15 colors of its own palette. #248 made bit 13 give a sprite 8 bits a
pixel, with the colors of the palette of the bitmap mode.

Until V4.2, bits 30..14 read 0, and a sprite had 32 or 64 columns and
rows, by its magnify bits. #267 made bits 20..14 its width and bits
27..21 its height, for a game that draws things at a distance, and set
a limit for the widths on a row.

## The attributes of the text

Until V3.4, the text had colors and no attributes (DEVICES.md §1.1):
the 12 bits of a screen word's foreground and of its background were
all color, and a write of `0x200` to the mode word wrote 0. The blank
that `nice_screen_clear` writes was `0x000FFF20`, white on black. #245
made bit 9 of the mode word turn the lowest bit of each blue into an
underline and a blink, and made the blank `0x000FFE20`, which is not
underlined with the attributes on.

## Routines for a host

Until V3.4, `nicebuild.py` built a program and nothing else: it joined
one of four start-up files, which start at 0, or with `--monitor` at
`0x8000`, and have one entry, `main`. Functions that a running program
loads and calls, as the BASIC of NiceMonMEGA65 calls machine code with
`USR`, were built by hand: clang, `nicewasm.py`, and niceasm, behind a
hand-written file with the jumps and the trap vector. Nothing called
`___wasm_start` there, so such functions used no memory that must be
started, or were translated as a library module. And `nicebuild.py`
left the `.bin` file to the assembler, so a file that could not be
written was the assembler's error. #246 gave it `--entries`,
`--export`, and `--limit`, which write that start-up code, and made it
write the `.bin` file itself.

## Quick instructions

Until V3.5, a constant that an instruction used was a word of its own
behind the instruction word, whatever its value, so `MOVE R1, 5` and
`SHL R1, R1, 2` were two words. Only a jump or a call to an address had
its distance in the instruction word. Two ideas to shorten the rest came
up in #252: a set of short forms in the reserved commands of the control
class, and a short constant in an operand field. The first became the
quick instructions of ISA.md §5.4, eleven commands, and
[review/decisions.md](review/decisions.md) says why not the second, nor
more of the first. A binary from before runs unchanged, as the commands
were reserved, and a binary of V3.5 halts at its first quick instruction
on an emulator or a core from before.

The assembler writes the short form by itself where it fits, but not for
a constant with a label in it, since the size of a statement never
depends on the value of a label. Tests whose addresses, traces, or cycles
were worked out by hand with two words for each constant are assembled
with `--long`, which keeps the long forms. The random programs of `hdl/`
moved from `0x10000` to `0x8000`, so that a quick instruction with a
constant of 17 bits can load an address in them.

The module of `bench.c` took 9690 words before and 7881 after, 19%
fewer, that of CoreMark 24702 and 20353, 18% fewer, and
`translator/test/safe.zig` 4920 and 4237, 14% fewer. The float library
went from 487 words to 298. The words per instruction that ran fell from
1.67 to 1.27 in `bench.c`, and from 1.50 to 1.35 in `hand.nasm`.

On the pipelined core, which fetches two words in a cycle, the cycles
hardly moved: `bench.c` took 2315385 cycles before and 2310356 after,
0.2% fewer, and `hand.nasm` 1239255 and 1240241, 0.1% more. Dhrystone
took 2249 cycles a run before and 2243 after, and CoreMark 1053968
cycles an iteration before and 1047822 after. The multi-cycle core, which
reads a constant word in a fetch of its own, gained: `bench.c` took
17770110 cycles before and 15732252 after, 11% fewer, `hand.nasm`
5323932 and 5106972, Dhrystone 16276 and 14605 a run, and CoreMark
7414177 and 6562033 an iteration.

The medians of `make timing-spread` in the `default` flow were 0.210 ns
on the core's own paths, 2.434 ns at the inputs, and 3.054 ns at the
outputs before, with 7178 LUTs and 3212 registers, and 0.108, 2.425, and
2.876 ns after, with 7255 LUTs and 3225 registers. In the `timing` flow
they were 0.151, 2.083, and 2.601 ns before, and 0.213, 2.184, and 2.960 ns
after. Each move is less than the range of the seven runs. The budget was
met in six of the seven in the `default` flow and in all seven in the
`timing` flow before, with every variant on the clock, and in five of the
seven in either flow after, with two variants of the `default` flow 0.041
and 0.038 ns short of the clock.

## The emulator's speed

Through `V4.1`, niceemu made some 35 million steps a second on an
i9-10850K, 422 host instructions a step, and 32 million with
`--step-rate` at a rate other than 1000000. A board runs the code of
[nice_car](https://github.com/MJoergen/nice_car) at 57 million, so
`--window --step-rate 57142857 --speed 57142857` ran its benchmarks at
little more than half their speed, 300 frames of `hires` in 9.1 s for
5.0 s, and nothing said so: the report was that of a host that keeps
the rate (#263).

A step paid for what few steps need. Memory found a page in a hash map,
behind a cache of the last page found, which missed whenever the code
and the data of a step were on different pages, 0.39 times a step in
`hires`. A read above `0x10000000` was tested against each device in
turn before it reached a byte window or the screen. Each step copied
the 16 registers for the trace, decoded its instruction a second time
for the jump counter, and returned to the loop of the run, which tested
for the keys, the frames, a skip, and a wait loop between two steps. A
shift ran a loop of a turn for each bit. And at a rate other than
1000000, each step divided 128 bits by the rate for its microseconds,
an eighth of its time.

Since `V4.2` the pages are in a table of two levels, the tests of an
address are in the order of how often a program gets there, the copy
is made only with `--trace`, a step is inline in a loop of `Cpu.run`
that returns only where the run has something to look at, a shift is a
closed form, and a step at a rate above 1000000 adds and compares.
`hires`, 300 frames with no wait, made 35 million steps a second
before, and 43, 47, 61, and 78 million after the first four of these,
216 host instructions a step at the end. CoreMark went from 36 to 78
million, with 3 of them from the shifts, and Dhrystone from 36 to 78,
with 8 from the shifts. At 57142857 steps a second, `hires` went from
32 to 73 million. The loop of `--link` made 28 million of it, with a
copy of the hidden state before each step, to undo one that a console
read stops, and makes 72 million while no read can wait and no
breakpoint, watchpoint, or single step is set. The 300 frames take
5.2 s in the window at the board's rate, with 85% of a host core. A
build with `ReleaseFast` gained 1 to 7% more when it was tried, and
one for the host's own CPU nothing, so the release stays `ReleaseSafe`
for a baseline CPU.

The window's title was always `niceemu`. Since `V4.2` it says what a
run keeps of `--speed` in each second in which the pacer gave up
catching up, and a line on stderr says it for the whole run.

Through `V4.1`, the pace of `--speed` counted the steps alone. With
`--step-time`, a write to a full FIFO of the sound or of its sample
player waits cycles that are no steps, so these took no host time: a
program that wrote 40000 samples to the sample player at 48000 Hz ran
the 0.75 s of its microseconds in 0.13 s at `--step-rate 1000000
--speed 1000000`. Since `V4.2` the pace runs those cycles as it runs
steps.

## Constants in the operand of a byte window

With `--byte-windows --no-bounds-checks`, nicewasm folded only the
offset of an access into the window's operand, so an access at a
negative constant from a pointer, or in a global array, took an `ADD`
first. Since `V4.2` the constant of that `i32.add` folds too (#264). With
`--trust-alignment` as well, the six phases of `bench.c` went from
1803062 cycles to 1665374, by `pipecycles.py`, and the program from 4587
words to 4443.
