# Seventeenth review of the repository, at commit 19b5b4f

Reviewed on 2026-11-29: `hdl/` after the removal of the interrupts (#162, `V3.0`, commit 596491c), at the head of `dev-V3.1`, commit 19b5b4f ("Review: no device for MP3's filterbank"). The question was what the removal leaves behind in the RTL, the simulation, and the formal checks: what can be simpler, which rules the interrupts imposed that nothing needs now, and which tests are redundant, vacuous, or have lost what they tested.

**How it was checked.** I read both cores whole, with `pipe_pkg`, `nice_pkg`, `trace_pkg`, `perf.vhd`, the formal wrappers of WRITE and of the cores' ports, ISA.md, MICROARCH.md, ASSUMPTIONS.md, and the removal's diff of each. Three fork agents took the rest, each in a scratch copy of the tree: the simulation of the cores (`tb_core`, the Makefile, the scripts, and every program of `hdl/test/`), the formal checks (every `.sby` file, wrapper, and `gen_formal` block), and the debug link with the devices beside the cores. I checked each of their findings against the tree, or by a run of my own, before it went in here.

A search of `hdl/` for the removed names (`interrupt`, `irq`, `nmi`, `vbase`, `in_service`, `rti`, `timer`, `wstep`, the saved PC and SR) finds nothing. What follows was found by a change tried in a copy, and never in the tree: a term dropped or a rule loosened, with the runs of the cores in nvc and the formal jobs with sby and Yosys 0.56; a fault put into a core or a device, to see which test fails; and the covers of each job, to see the cycle each is reached in. On the unchanged tree the runs of the pipelined core, `tb_link` on it, and `tb_trace` pass, 189 lines of `PASS`. The benchmarks ran on the pipelined core in nvc, unchanged and with the change of §1.1. Vivado ran twice for §5. `make -C hdl test` in GHDL, `make lint`, and CI's Yosys were not run on any trial.

## Summary

**The removal was thorough.** No port, state, register, or device of the interrupts is left in `hdl/`, and nothing in the debug link's RTL: its reserved words are the default of a read mux, with no register behind them. What remains is of the second order.

**One rule lost its reason** (§1.1). A store into the I/O range waits in WRITE until the bus accepts it. The timer needed that, and no device does now; only the trace writer's order of a console byte and its line. Without the rule the float benchmark takes 3.2% fewer cycles on the pipelined core, and 4.8% fewer with the FPU inline, since each operand of the FPU is such a store.

**Two terms are dead** (§1.2, §1.3): a control word counts as a change of SR, which `INT` and `RTI` were, and the event counters test for a jump that halts, which `RTI` was. Without the first, WRITE's proof checks what it does not check today: that a control word leaves SR alone.

**Five tests lost what they tested** (§2). Watchpoint 1 watched the read of a vector, and now hits in no run (§2.1). The random programs ran 3000 steps for the interrupt requests spread over them, and spend most of them in a loop of a few instructions (§2.2). The checks of the link's reserved words follow the registers that went, and leave four words unread (§2.3). A run of `tb_trace` and some steps of `tb_link` and `tb_debug_link` repeat others (§2.4, §2.5). And the test programs keep the set-up of E, of VBASE, and of the vector tables (§2.6).

**The formal checks can say more with less** (§3). Two of the four assumptions that only the bounded check held are facts of one stage now (§3.1), some properties of WRITE are simpler with three modes (§3.2), and one assumption, four covers, a signal, and a property of the multi-cycle core check nothing (§3.3). Two gaps are older than the removal: the hold of the reads for a watchpoint has no formal check (§3.4), and no step after a pause lies inside the bound of the whole core's check (§3.5).

**Some sentences are not so** (§4): the order of a step's report and its count, and that only the simulation reads `retire_o`.

Four ideas were weighed and are not proposed (§5), one of them measured.

**Every finding is closed** on `dev-V3.1`, with a commit for each or for a pair, and a **Resolved** paragraph under each. Every store of the pipelined core retires as it goes into DBUS's register (§1.1): the float benchmark takes 3.2% fewer cycles, and 4.8% fewer with the FPU inline. A control word no longer counts as a change of SR (§1.2), and the event counters count every step (§1.3). Watchpoint 1 hits (§2.1), the random programs are 100 of 300 steps (§2.2), every reserved word of the link is read (§2.3), `tb_trace`'s limit is at the step that halts (§2.4), two programs stand for the halt reason 2 (§2.5), and the set-up of the interrupts is out of the test programs (§2.6). One finding came while fixing: the breakpoint at a jump's target hit nowhere (§2.7). The proofs of WRITE and DBUS hold two of PREPARE's assumptions for every cycle (§3.1), WRITE's properties say the same with less (§3.2), and the checks that checked nothing are out (§3.3). The sentences of §4 are put right, and the idea that was measured is in decisions.md (§5).

Three issues came of it: #223, a formal check of the hold for a watchpoint (§3.4); #224, a step after a pause inside the bound of the whole core's check (§3.5); and #225, why the core grew.

**Three things are worse than before, or not known.** The pipelined core is larger since §1.1: 7521 LUTs at the median of `make timing-spread`, where 7090, with the registers as before. It lost logic there, and the cause was not found (#225). The cycle model is within 4% of the core for `float.c` with `--inline-fpu`, where it was within 1%, by two errors that canceled. And the 1.62 M cycles a frame of the MP3 decoder of #217 were not measured again, as its sources are not in the repository.

The timing is no worse. Over the seven variants of `make timing-spread` on the MEGA65, the core's median slack is 0.394 ns in the `default` flow, where 0.255, and 0.183 ns in the `timing` flow, where 0.165, and the budget is met in 7 and 6 of the 7 runs, where 4 and 4. hdl/README.md has the table of both flows, run on the head.

On the result `make test` passes, with 1845 lines of `PASS`, and so do every `make typecheck`, `make -C hdl lint`, the 45 jobs of `make -C hdl formal`, the 653 programs of `make -C hdl programs` on each core in nvc, and `release.py figures`. The benchmark's programs, Dhrystone, and CoreMark ran on the pipelined core in nvc after §1.2, with their results checked. Not run: `make slow` as a whole, with those programs on the multi-cycle core, whose RTL changed only in a comment and a property, and `make -C emulator window-test` and `make ymfmcheck`, which the fixes do not touch.

What is left is the release's: the push of `dev-V3.1`, a green CI run on the new head, and `release.py check`, whose stamp is of an older head. The table of hdl/README.md for what a system may add to the core's ports is of 2026-11-25, one run of each flow and board, and was not run again. On the MEGA65, the seven runs of each flow now leave `dbus_ack_i` 1.4 to 3.1 ns and `instret_o` 2.3 to 3.5 ns, inside the nanosecond that the table allows itself. The board needs no change: there only the counters read `instret_o` and `retire_o`.

## 1. Rules and terms that the interrupts left

### 1.1 A store into the I/O range waits for the bus

A store into memory retires when it goes into DBUS's register. A store into the I/O range, `0xFFFFFF00` and above, retires only when the bus accepts it, a cycle later at the earliest: `w_r.busy` in `src/pipe_write.vhd`, MICROARCH.md §5.3, and ASSUMPTIONS.md item 7. The rule had two reasons. The timer counted steps, and had to see a store in the cycle of its step; the timer is gone. And the trace writer prints a console byte before the line of its step (`src/trace_pkg.vhd`, contract d), which only the simulation needs.

No device needs the rule:

- `mpu`, `fpu`, `opm`, `pcm`, `sd_regs`, `net_regs`, `eth_regs`, and `wb_dmux` have no port for a step, a retire, or a run.
- `perf.vhd` ignores every write, and counts a store when the bus accepts it. `tod.vhd` and `fetch_stats.vhd` work by cycles.
- The debug link takes `paused_o` and `halted_o`, which rise only once the bus is quiet.
- A read after the store waits for it, by rule 3 of §5.3.

MICROARCH.md §5.3 gives one more reason, that "a device sees the store in the cycle its instruction is counted on `instret_o`". That is not so today: an instruction with a data read is counted when the bus accepts its last read, before its store.

In a copy of the tree where every store retires as it goes into the register, 182 of the 189 lines pass. The seven that fail are `console`, `input`, `fpudec` and its three variants, and `random 15`. In the four whose diffs were read, a console byte comes one trace line late, and nothing else differs. The cycles on the pipelined core, each program with its results checked:

| Program | Now | Without the rule | |
|---|---|---|---|
| `bench.c` | 2341190 | 2333026 | −0.35% |
| `hand.nasm` | 1247655 | 1246245 | −0.11% |
| `float.c` | 577066 | 558644 | −3.2% |
| `float.c` with `--inline-fpu` | 331137 | 315206 | −4.8% |

[decisions.md](decisions.md) has "A store into the math unit that retires when it goes into the register", dropped as too little for a special case of the I/O range, on the figures of the first two rows. Without the rule there is no special case: one goes. The float programs gain ten times as much, as every operand of the FPU is a store into the I/O range. And a read loads right after such a store, as after a store into memory, which #210 asked for and was dropped for the decode it needed in PREPARE.

No formal property names `busy`. The timing and the size were not measured.

**Fix:** let every store retire as it goes into the register, and take `busy` out of WRITE. The trace writer holds the line of a step that stored to the console until the byte has come, and the last line of a run likewise. `bench/pipecycles.py`, the figures, MICROARCH.md §5.3, ASSUMPTIONS.md item 7, contract d, and the two entries of decisions.md follow, with `make timing-spread` before and after.

**Resolved.** Every store retires as it goes into DBUS's register, and WRITE has no `busy`. `sim/trace.vhd` holds the line of a step that stored to the console until its byte has come, with the lines behind it and the end of the run. `tb_trace` puts its last store to the console on the bus after the report of the halt, which the old writer fails in three of its four runs. All 597 lines of both cores, the link, and the trace pass in nvc, and so do the formal jobs of the five stages, the pipeline, and the multi-cycle core.

`make timing-spread` on the MEGA65 gives the core a median slack of 0.434 ns, where 0.255, with a least of 0.017 ns, where −0.005, and the budget is met in 7 of the 7 runs, where 4. The size grew, though: the routed core of the boards' variant has 7519 LUTs, where 7108, with 3283 registers as before, and each of the seven variants has 129 to 418 LUTs more. A synthesis with the hierarchy kept gives WRITE 4164 LUTs, where 3811, all in the next values of the registers, which Vivado decomposes otherwise. The cause was not found, and #225 asks for it: the two variants without watchpoints grew by 129 and 157 LUTs, and the five with them by 349 to 418.

The cycles on the core are those of the table. Dhrystone takes 2251 cycles a run, where 2253, and CoreMark 1059426 an iteration, where 1068822. `bench/pipecycles.py` has the rule, with its tests derived again, and each one that has no FPU and sets no option agrees with the core step by step. It is 333 and 79 cycles below the core on `bench.c` and `hand.nasm`, as before. Its averages for the FPU no longer give both float programs within 1%: `float.c` is 0.4% over the core, and 3.6% under it with `--inline-fpu`, since two errors that canceled before no longer do (HISTORY.md, Stores into the I/O range). The documents now say within 1% and 4%, and that the model leaves out a push through `X_W` too, which keeps the FPU busy.

The figures of bench/README.md, MICROARCH.md §5.3 and §9, ASSUMPTIONS.md item 7, contract d, HISTORY.md, and the release notes follow, and the two entries are out of decisions.md. One figure was not measured again: the 1.62 M cycles a frame of the MP3 decoder of #217, in translator/DESIGN.md, decisions.md, and the release notes, whose sources are not in the repository. It should be lower now.

### 1.2 `uop_may_sr` counts a control word

`uop_may_sr` of `src/pipe_pkg.vhd` says that a micro-operation may change SR: one that writes R14, an operation with the M bit, and any control word, `k = UOP_CTRL`. The last was for `INT` and `RTI`. A control word that runs now halts, and one that is skipped changes nothing (ISA.md §5.3).

The term costs a cycle at times: behind a skipped control word, PREPARE waits one cycle more for the condition, and for R14 as an operand. And it hides a fault. PREPARE's model of SR (`f_sr_free`) lets SR change under any micro-operation that `may_sr` marks, so a control word that cleared SR without a halt passes WRITE's proof today. Without the term the same fault fails `f_sr_stable`.

Without the term, the 189 lines pass, and so do the proofs and covers of WRITE, PREPARE, and DECODE and the cover and the 12 cycles of the whole core.

**Fix:** drop the term, with `make timing-spread` before and after.

**Resolved.** The term is out of `uop_may_sr`. `test/readwait.nasm` has a fourth case, a conditional read behind a skipped `HALT`, which must not wait: with the term, `tb_core` counts 2 waits for the condition, where the check wants 1. `bench/pipecycles.py` and `bench/hazards.py` no longer count a control word as a writer of SR, and the model has a test of the same case, which agrees with the core step by step. All 597 lines of both cores, the link, and the trace pass in nvc, and the proofs and covers of WRITE, PREPARE, and DECODE, and the cover and the 12 cycles of the whole core. No benchmark has a skipped control word, so the cycles of `bench.c`, `hand.nasm`, the float programs, Dhrystone, and CoreMark on the core are those of §1.1. `make timing-spread` on the MEGA65 gives the core a median slack of 0.394 ns, where 0.434 after §1.1, which is noise by `SPREAD`, with a least of 0.041 ns, where 0.017, and the budget is met in 7 of 7 runs as before. The routed core of the boards' variant has 7533 LUTs, where 7519.

### 1.3 The event counters test for a step that halts

`src/perf.vhd` counts a skip or a jump only for a step with `retire_i.halt = HALT_NONE`. Before the removal an `RTI` outside a routine was a jump that halted. Now only a control word halts, which is no jump (`writes_r15`) and, as it ran, no skip. So the term is implied by both cores. On a board it sits on `retire_o`, among the core's longest paths (§4.2).

`tb_perf` reports "a jump that halts", which no core does, and two steps with a reserved control word, one skipped and one that halts. The two were the steps of the counter of interrupt entries. With `writes_r15` true for every reserved control word, `tb_perf` passes, so they catch nothing; without them it passes, and still fails without the term.

**Fix:** drop the term, the three steps, and the halt of `formal_perf`'s model.

**Resolved.** `perf.vhd` counts every step reported, and `formal_perf`'s model has no halt input. `tb_perf` loses the jump that halts and the skipped control word. It keeps the reserved control word that halts, which is not dropped as the fix said: without the term it is the step that shows that such a word is no jump. With `writes_r15` true for every reserved control word, `tb_perf` fails now, with five jumps for four. `tb_perf`, the runs `perf` and `events` of both cores, and the formal job pass.

## 2. Tests that lost what they tested

### 2.1 Watchpoint 1 never hits

`WATCH_watches` of `hdl/Makefile` was `20rw 102r FFFFFF20w 1Fr`: watchpoint 1 watched the read of a vector. It is `1Crw 1Dw FFFFFF20w 1Br` now, and watchpoint 1 watches the writes of `OTHER`, which `test/watches.nasm` only reads. That read is a good test, of the kind that must not hit. But no run has a hit of watchpoint 1: `stops.out` has `w 0`, `w 2`, and `w 3`. `tb_link` uses watchpoint 0 alone.

With a fault in both cores, "watchpoint 1 never hits", the four runs of `watches` pass with their stops, and so does `tb_link` on both cores. The same fault for watchpoint 0, and the kinds ignored or swapped, each fail them.

**Fix:** a store to `OTHER` after its read. Tried: `w 1` comes twice, and the fault then fails the four runs.

**Resolved.** `test/watches.nasm` stores to `OTHER` after it reads it, so each pass has a stop at watchpoint 1, and the list is `1Erw 1Fw FFFFFF20w 1Dr`. The four runs of `watches` pass on both cores, with `w 1` twice in each list of stops. In a copy with the fault, a watchpoint 1 that never hits in either core, the four lists of stops fail.

### 2.2 The random programs loop

`RANDOM_STEPS` is 3000, for 30 seeds. The steps were the range over which the interrupt requests of a run were spread. A random program has little to run for that long: 28 of the 30 reach the limit, and 21 end in one loop of at most 13 instructions for their last 2735 steps or more. Seed 30 runs one word, a `?!F1 JMPR` to itself, 2983 times: a jump back may pick itself as its target. A loop closed by `?!F1` or `?!F0` never ends unless R14 is written.

The distinct instructions run, for the same steps of the emulator in all:

| Seeds and steps | Distinct instructions |
|---|---|
| 30 of 3000 | 3393 |
| 90 of 1000 | 10692 |
| 300 of 300 | 32233 |

The seeds 1 to 8 run again with pauses, and four of them pause inside a loop of 2 to 9 instructions. The docstring of `test/random_prog.py` says that "most of the program runs", and the seeds 1 to 30 run 34% of their instructions.

**Fix:** more seeds of fewer steps, and no jump back to itself.

**Resolved.** `make test` runs 100 random programs of 300 steps, and the first 30 of them again with pauses and with held ones. A jump back no longer picks itself, in either kind of jump back of `random_prog.py`. The 100 runs reach 11169 different instructions in 29687 steps, where the 30 reached 3393 in 86187, and they take less than half the time: 24 s for 56 s in GHDL on the pipelined core. The share of a program that runs stays at 34%, as a loop on `?!F1` or `?!F0` still ends a run, and that is why the runs are many and short. The docstring says so now. Seeds 1 to 1000 pass on both cores, and `make random-sweep` takes 4 minutes where it took an hour.

### 2.3 The link's reserved words

DEBUG.md §6 reserves `0xFFFFFFD0`–`0xFFFFFFD3`, `0xFFFFFFD7`, and `0xFFFFFFDC`–`0xFFFFFFDF`. The tests read the words that were registers: `tb_debug_link` reads D0 to D2 and D7, and `tb_link` D0 to D3 and D7. They are the checks of the saved PC, the saved SR, and the NMI request, converted (commit 4f642da). With a fault, a reserved word that reads 0x55:

| Word | `tb_debug_link` | `tb_link` |
|---|---|---|
| D1 | fails | fails |
| D3 | passes | fails |
| DC | passes | passes |
| DF | passes | passes |

The formal job does not see it either: with every word of D0 to DF that has no register free to read anything, its two proofs pass.

**Fix:** one read and one write of the 16 words from `0xFFFFFFD0` in `tb_debug_link`, where the registers among them have known values, in place of the checks word by word; `tb_link` keeps one.

**Resolved.** `tb_debug_link` writes `0xFFFFFFD0`–`0xFFFFFFD3`, `0xFFFFFFD7`, and `0xFFFFFFDC`–`0xFFFFFFDF`, and then reads the 16 words from `0xFFFFFFD0` at once, while the core is paused and again while it runs. Only the number of watchpoints at `0xFFFFFFD5` is not 0 there. `tb_link` keeps the held case, with the first and the last word of each range. Both write every bit of the control register above bit 5, where they wrote bits 6 to 10. With the fault, a word that reads 0x55, both testbenches now fail for D0, D3, DC, and DF.

### 2.4 `tb_trace`'s `limit` run repeats `skip`

The run `limit` was `nmi`, a step limit at the NMI. It is a step limit of 6 now, as `skip` is one of 4, and both take the same branch of `sim/trace.vhd`. No run has the case beside it: a halt in the step of the limit, which must print the halt and exit with its status.

**Fix:** the limit at 7, the step of the halt. Tried: it passes, with "Halted (reserved control instruction) after 7 steps".

**Resolved.** The run `limit` has its limit at 7, the step of the halt, and must end as the emulator's does: "Halted (reserved control instruction) after 7 steps" and the exit status 2. A `sim/trace.vhd` that stops at the limit before it looks at the halt fails the run, and passed the old one. `tb_trace`'s variable for the data of a read, which nothing read, is gone.

### 2.5 Five programs for one halt reason, and a host of version 1

`tb_link` runs five programs for the halt reason 2: the control commands 1, 2, 3, and 31, and a `HALT` with bit 0 set. They replaced the tests of the reasons 3 and 4. Each core has one branch for them, `iw(25 downto 0) /= 0`, the link sees one code, and `emulator/test/reserved.nasm` runs every command on both cores.

`tb_debug_link` ends with "a host of version 1", which writes bits 0 to 3 of the control register only. DEBUG.md §9 turns such a host away since major 1. What the steps check is the rule of §9 for a new minor: a host that turns nothing on gets no notice but `h`.

**Fix:** one command and the `HALT` in `tb_link`, and the right name for the host.

**Resolved.** `tb_link` runs two programs for the halt reason 2: the control command 31, and the `HALT` with bit 0 set. The steps at the end of `tb_debug_link` are named for what they check, a host that turns no feature on, which gets no notice but `h`.

### 2.6 Set-up for E, VBASE, and the vector tables

The test programs keep lines that served the interrupts:

- **`MOVE R14, 0x40000001`** in `breaks.nasm` and `watches.nasm`, and **`MOVE R14, 0x40000000`** at the start of `latecount.nasm` and `hazard.nasm` and in `sidefx_prog.py` and `pcfx_prog.py`: E set, or VBASE. `latecount.nasm` sets "E = 1 again" once more, and `twocycle.nasm` and `r14cond.nasm` have a line each.
- **`hazard.nasm`** holds U at 0 at the end of each instruction, which kept VBASE a valid table: an `OR` after `MOVE[M] R14, 0`, and `x6`, whose comment "U = 0 again" is wrong, as the line clears F1 and Z. Without them the program still ends with R12 = 0.
- **`JMP start` and an `.ORG`** over vector tables that are gone, in `r14cond.nasm`, `readorder.nasm`, `instret_late.nasm`, and `hazard.nasm`, where the comment "words 0,1" is of a jump of two words. `pcfx_prog.py` keeps its trampoline at word 10 because words 8 and 9 were vectors.
- **The tails where `INT` stood**, in `readorder.nasm` and `instret_late.nasm`, repeat reads above them.
- **`instret_late.nasm`'s comments** give each count one too low. Without the `JMP start` they are right.
- **E, I, `?E`, and `?I`** as names, in `r14cond.nasm`, `twocycle.nasm`, and `jumpwords.nasm`. The conditions are `?F0` and `?F1`.

**Fix:** take the lines out, and name the bits as they are.

**Resolved.** The lines are out: the `MOVE R14` of `breaks.nasm`, `watches.nasm`, `latecount.nasm` (two), `hazard.nasm`, `twocycle.nasm`, `r14cond.nasm` (two), `sidefx_prog.py`, and `pcfx_prog.py`; `hazard.nasm`'s `OR`, and its `x6`, whose label is on the next instruction now; the `JMP start` and the `.ORG` of the four programs; and the tails of `readorder.nasm` and `instret_late.nasm`, whose counts are right now. The breakpoints are "2 3 6 8" and the watchpoints "1Crw 1Dw FFFFFF20w 1Br", with the same stops. The bits and the conditions are F0 and F1 in `r14cond.nasm`, `twocycle.nasm`, and `jumpwords.nasm`. `pcfx_prog.py` keeps its trampoline at word 10: nothing says why it is there, and nothing is simpler with it elsewhere. One line of `twocycle.nasm` marked an instruction that runs with 0xBAD, as `R14++` clears X before it: it is `?X` now, and skipped. Every run of both cores passes in nvc, 597 lines, and the two terms that ASSUMPTIONS.md says `breaks` and `watches` catch still fail them when dropped.

### 2.7 The breakpoint at a jump's target hits nowhere

Found on 2026-11-29 while §2.6 was fixed, and no trace of the interrupts. `breaks.nasm` lists the breakpoints "4 5 8 C", and C was its `HALT`, the target of the `?Z JMP` when it is taken. Since a jump is one word (commit 9e2cc84, `V3.0`) the `HALT` is at A, and C lies behind the program. The run stopped six times, never at a jump's target, and passed: the emulator did not stop there either, and `check_breaks` compares the two lists and nothing else. §2.1 passed for the same reason.

**Fix:** the address, and the number of stops, counted by hand, beside the comparison.

**Resolved.** The list is "4 5 8 A", the program's comments give its words as they are, and the run stops seven times on both cores, the last time at the `HALT`. `check_breaks` fails unless the emulator stops as often as `STOPS_breaks`, 7, or `STOPS_watches`, 16, say, which are counted by hand in the programs. With the old list the run fails: "the emulator stops 6 times, and 7 by hand".

## 3. The formal checks

### 3.1 Two assumptions that a stage's proof can hold

PREPARE's proof assumes four things that no stage's proof gives it, and `p_check` of `src/pipeline.vhd` asserts them in the whole core, for 12 cycles and in simulation: `f_keep`, `f_keep_read`, `f_accept`, and `f_st_queue`. Two are facts of one stage:

- **`f_accept`**, that WRITE takes no micro-operation in a cycle it flushes, passes as an assertion of WRITE's proof.
- **`f_st_queue`**, since the store register carries stores alone: WRITE's half, a store only from a valid micro-operation that stores, passes in WRITE's proof, and DBUS's half, a store that waits only after one came or was held, in DBUS's. What stays between the stages is that PREPARE has no read on the bus then.

**Fix:** assert them in the two proofs, and say so where the assumptions are.

**Resolved.** WRITE's proof asserts `f_accept`. `f_st_queue` follows from two properties named `f_st_src`. WRITE's says that it queues a store only from a valid micro-operation that stores, while PREPARE has no read on the bus, which WRITE sees on `rd_stb_i`, so nothing of the assumption stays between the stages. DBUS's says that a store waits only if WRITE queued one a cycle ago, or one waited then that the bus did not accept, and that none waits after a reset. `p_check` no longer asserts the two, as it asserts none of the others that a stage's proof holds, and it keeps `f_keep` and `f_keep_read`. The comments at the assumptions and hdl/README.md say which proof holds which.

Four faults in scratch copies fail the proofs: a store queued beside a read fails WRITE's `f_st_src`, an accept in a cycle with a flush fails `f_accept`, a store register that a read sets fails DBUS's `f_st_src`, and one that the reset leaves fails the bus checker's `f_reset` first. The proofs and covers of WRITE, DBUS, and PREPARE pass, the 12 cycles and the cover of the whole core, and all 597 lines of the simulations in nvc.

### 3.2 WRITE's properties with three modes

`formal/formal_pipe_write.vhd`, since WRITE has no mode for a wait or a vector:

- `f_takes` needs no `w.mode = RUN_ST`, in the assertion and in PREPARE's assumption. The header's sentence that it "holds only in RUN_ST" is not so.
- `f_halt_quiet` and `f_pause_quiet` are one property of `w.mode /= RUN_ST`.
- The mode in `f_exec` follows from `f_idle`.

All pass. `f_run`, `f_mode_free`, `f_idle`, `f_wdecoded`, `f_go_owed`, `f_brk_wait`, and `f_wch_any` are needed as they are.

**Fix:** as listed.

**Resolved.** `f_takes` has no mode, as an assertion of WRITE and as an assumption of PREPARE, and the header says what it compares. `f_stop_quiet` is the one property of a WRITE that does not run, in place of `f_halt_quiet` and `f_pause_quiet`. `f_exec` has no mode, and `f_idle` says `w.mode /= RUN_ST`. The proofs and covers of WRITE and PREPARE pass, and the 12 cycles and the cover of the whole core.

### 3.3 Checks that check nothing

- **`f_fwhy_range`** of `formal_fetch_stats.vhd` assumes a flush cause below 4. There are four, in two bits, since the interrupt's went. The proof passes without it.
- **Four covers of DECODE**, `c_three`, `c_queue`, `c_skid`, and `c_redirect`, are reached in the reset cycle, on registers that are free there. With `rst_i = '0'` they are reached in cycle 2 or 3. This is older than the removal.
- **`regs_d`** of `core_check.vhd` is assigned and never read.
- **`f_halt_state`** of `multicycle.vhd` was needed by the proof of `waiting_o`. The proofs pass without it, and the comment above it still says "a wait is at a boundary".

**Fix:** take them out, and make the covers start after the reset.

**Resolved.** `f_fwhy_range` and `f_halt_state` are out, and so is `regs_d`. The comment above the multi-cycle core's invariants names what they say, without the wait. The four covers of DECODE want `rst_i = '0'`, and are reached in cycles 2 and 3. The proofs and covers of the fetch statistics, DECODE, and the multi-cycle core pass, and the cover of the whole core, which shares `core_check`.

### 3.4 The hold for a watchpoint has no formal check

While a watchpoint is enabled, PREPARE issues no first data read of an instruction behind an older one in WRITE (`watch_ok`, MICROARCH.md §6.1). With `watch_ok := true`, PREPARE's proof and the 12 cycles of the whole core pass. The same fault for the pause, `pause_ok := true`, fails the bounded check at `f_brk_miss`. So the hold for a watchpoint is checked by simulation alone. The interrupts' hold sat in the same place, with a check of its own.

**Fix:** an issue. A property of `core_check` for it wants a model of the reads of a step, which is work of its own.

**Resolved.** Filed as #223. Checked again on the tree with the fixes above: without the hold, PREPARE's proof and cover and the 12 cycles of the whole core pass, and in simulation the stops of `watches` and `watches_stall` fail. A cover of a pause after a hit is reached at step 10 of the whole core.

### 3.5 No step after a pause lies inside the bound

`formal/pipeline.sby` checks 12 cycles, and says in its header that the first step after a pause comes at cycle 12 of its cover, and after a register write at 13. Before the removal they came at 9 and 10. So `f_go_report` and the exemption of the first step from a breakpoint are never met to their end in the whole core; `formal_pipe_write` covers the first, in WRITE alone. 13 cycles took 672 s where 12 take 228 to 298 s, on a loaded machine.

**Fix:** an issue, as the cost is CI's: 13 cycles, or a start of the bounded check from a paused core.

**Resolved.** Filed as #224, with the two ways to close it. With nothing else on the machine, the 12 cycles take 169 s.

## 4. What the documents say that is not so

### 4.1 The order of a step's report and its count

`src/perf.vhd`, MICROARCH.md §8, and hdl/README.md say that a core reports a step no later than it counts it on `instret_o`, so that a read of an event counter counts what came before it. In the pipelined core it is the other way around for an instruction with a data read: it is counted when the bus accepts its last read, and reported when it retires. `tb_core` asserts that order. The conclusion holds for another reason: a skipped step makes no read, so it is counted where it is reported, and no younger read loads behind a write of R15 (§5.3, rule 2).

**Fix:** the three sentences, with that reason.

**Resolved.** `src/perf.vhd`, MICROARCH.md §8, and hdl/README.md give the reason that holds: a core issues no read of a younger instruction before it has counted the older one, a skipped instruction makes no read and is counted in the cycle it is reported, and no younger read is issued behind a write of R15. They say that the pipelined core counts an instruction with a data read before it reports it.

### 4.2 `retire_o` is read on a board

hdl/README.md's table of ports says "Simulation only" of `retire_o`, and `hdl/timing.tcl` leaves its paths out, "which only the trace and the statistics read". The event counters read it (DEVICES.md §3), and a board wires it to them. In a build of the core with the counters, out of context, the worst path into them had 1.20 ns of slack, from WRITE's micro-operation into the jump counter, where the core's own worst had 0.53 ns.

**Fix:** say who reads it, and what `make timing` leaves out.

**Resolved.** hdl/README.md's table of ports and its text, `src/trace_pkg.vhd`, and MICROARCH.md §6 say that the event counters read `valid`, `skipped`, and `iw` of the report, on a board too, and that the registers of the report are what a design must not read. `hdl/timing.tcl` and the README's account of `make timing` say that the paths into the event counters and the fetch statistics are not in its build, and so not in its reports.

### 4.3 Small points

- **hdl/README.md, `G_WATCH_AT`:** the example `1Erw 102r` names the vector.
- **hdl/README.md, `tb_debug_link`:** the reserved words "while the program runs, paused, and held"; held is in `tb_link`.
- **hdl/README.md, the link:** the list of the reserved words lacks `0xFFFFFFF7`, and "bits 6 to 10" of the control register read 0 where DEBUG.md §6 says so of every bit above 5.
- **hdl/README.md, DBUS's proof:** "the access that waits in `st_r`" is a store.
- **hdl/README.md, the probes:** `pcm` and `sound` are not among the probes that the cores leave out.

**Fix:** as listed.

**Resolved.** The example of `G_WATCH_AT` is `1Crw FFFFFF20w`, two of the watchpoints of `watches`. The link's list of reserved words has `0xFFFFFFF7`, and says of the control register what DEBUG.md §6 says, the bits above bit 5. DBUS's proof names the store that waits in `st_r`. The probes that the cores leave out have `sound` and `pcm`, which run with `--step-time`, and whose units `tb_opm` and `tb_pcm` test. The sentence on `tb_debug_link` was put right with §2.3, where the test came to read every reserved word while the program is paused and while it runs.

## 5. What was weighed, and is not proposed

- **A register between the core and the counters**, for `instret_o`, `retire_o`, and the bus events. It can be done with no change to what a program reads: the counters take every input a cycle late and return their next value, and the runs of both cores and the unit tests pass, 382 lines. It gains nothing that can be measured: the worst path into the counters went from 1.20 to 1.48 ns, inside the range of a placement.
- **`BOUNDARY` of the multi-cycle core joined with `RETIRE`.** It would save a cycle in each instruction of the core that is kept simple.
- **A pause that lets the pipeline drain**, in place of the flush at the boundary. It is a new design with no saving in sight.
- **R14 and `@R0` as destinations as often as the others in the random programs.** Their share of the instructions run changes by a point.

**Resolved.** The first, which was measured, is in [decisions.md](decisions.md), as §4.2 now tells a reader that `make timing` does not see those paths. The other three stay here.

## 6. What was checked, and found right

- **The debugger's stops.** The count of commits, rule 4, `after_go`, `brk_wait`, and the step boundary of WRITE all serve the pause, the breakpoints, and the watchpoints, and came for them (#48). Each mode of `tb_core` has a part of its own: pulses that are withdrawn, a pause that is held, single steps, and a pause that meets a breakpoint.
- **`instret_o`** in the cycle of the count, which a read of `INSTR_LO` needs.
- **DBUS**: its tags tell the ACK of a read from that of a store, and its register carries stores alone.
- **The debug link**: no register, decode, or state of the interrupts is left, and nicedbg uses none of the reserved words. `perf.vhd` and `fetch_stats.vhd` were renumbered without holes.
- **The proofs are not vacuous.** Seven faults put into WRITE each fail at the property expected, and a cover of every assertion's condition is reached in the proofs of the five stages, the multi-cycle core, the whole core, `perf`, and `fetch_stats`.
- **`tb_core`, `wb_mem`, `trace.vhd`, the Makefile, and the scripts** have no generic, port, process, or target of the interrupts.
- **What #162 decided** stays decided: SR's bits as storage, and the control commands 1 to 3 reserved (decisions.md).
