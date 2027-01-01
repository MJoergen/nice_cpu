# hdl

The FPGA implementation of NICE, in VHDL-2008. The design follows
[doc/MICROARCH.md](../doc/MICROARCH.md), and [doc/ISA.md](../doc/ISA.md) is
the specification.

This directory holds two cores, and the test setup that checks them
(MICROARCH.md §9): a memory model, a console, and a trace writer whose
output can be compared with `niceemu --trace`. The pipelined core is the
one of MICROARCH.md, and the default. The simple multi-cycle core came first,
and is the working reference for it. [ASSUMPTIONS.md](ASSUMPTIONS.md) lists where the
pipelined core settles a question that MICROARCH.md leaves open, or
departs from it.

**Terms.** The pipelined core's stages are FETCH, DECODE, PREPARE, WRITE,
and DBUS; the table under [The pipelined core](#the-pipelined-core) says
what each does. `wb_dmux` is [the data bus decoder](#the-data-bus-decoder),
which puts the memory and the devices on the core's data bus. The debug
link's side port is for a client inside the system, such as a debugger on
the board ([The debug link](#the-debug-link)). `make slow` in the top
directory runs the benchmark, Dhrystone, CoreMark, and the float
benchmark (`float` and `float_inline`) on both cores at once, and with
them `make -C emulator fpu-long` and the C library's
fuzz, `make -C runtime/libc fuzz`. `release.py check` records what it
and `make timing` found in the release stamp
([release/RELEASE.md](../release/RELEASE.md)).

- [Folder contents](#folder-contents)
- [Running the tests](#running-the-tests)
- [Integrating the core](#integrating-the-core), with [Timing](#timing)
- [The multi-cycle core](#the-multi-cycle-core)
- [The pipelined core](#the-pipelined-core)
- [The data bus decoder](#the-data-bus-decoder)
- [The debug link](#the-debug-link)
- [The memory model](#the-memory-model)
- [The console](#the-console)
- [The math unit](#the-math-unit)
- [The floating-point unit](#the-floating-point-unit)
- [The sound](#the-sound)
- [The sample player](#the-sample-player)
- [The performance counters](#the-performance-counters)
- [The clock of the time of day](#the-clock-of-the-time-of-day)
- [The word of random numbers](#the-word-of-random-numbers)
- [The fetch statistics](#the-fetch-statistics)
- [The SD card controller](#the-sd-card-controller)
- [The network station](#the-network-station)
- [Ethernet frames](#ethernet-frames)
- [The trace writer](#the-trace-writer)
- [What the tests check](#what-the-tests-check)
- [The formal checks](#the-formal-checks)

## Folder contents

| Path | What it is |
|---|---|
| [CODING_STYLE.md](CODING_STYLE.md) | The style of the VHDL. |
| [vsg.yml](vsg.yml) | The rules of CODING_STYLE.md for vsg, which `make lint` runs. |
| [sim.mk](sim.mk) | The commands of the simulators, GHDL and nvc, for the Makefile and `bench/Makefile`. |
| [ASSUMPTIONS.md](ASSUMPTIONS.md) | Where the pipelined core settles a question that MICROARCH.md leaves open, or departs from it. |
| [timing.tcl](timing.tcl) | The Vivado script of `make timing`: the pipelined core, the FPU, the sound, its sample player, the word of random numbers, the port for Ethernet frames, or the SD card controller alone, placed and routed, and its worst paths. |
| [src/](src/README.md) | The synthesizable VHDL: the two cores, their shared packages, and the devices. |
| [sim/](sim/README.md) | The trace writer, the memory model, the SD card engine, and the station of the Ethernet frames, for simulation only. |
| [test/](test/README.md) | The testbenches, the test programs, and the scripts that run them. |
| [formal/](formal/README.md) | The formal checks: the checkers of the ports, and a wrapper and a SymbiYosys job for each unit that is checked. |

## Running the tests

    cd hdl && make test

You need GHDL, Python 3, and Zig 0.17 for the emulator. Tested with
GHDL 6.0.0-dev and GHDL 4.1.0 (mcode backend). CI installs 4.1.0, the
`ghdl` package of Ubuntu 24.04.
`make lint` needs vsg, `make formal` Yosys, SymbiYosys, and their solvers
(The formal checks), and `make timing` Vivado 2025.1 (Timing).

| Target | What it runs | Takes |
|---|---|---|
| `make test` | The synthesis check, the unit tests, `tb_trace`, and the test programs on both cores, each run compared with the emulator ([What the tests check](#what-the-tests-check)). | 7 minutes in GHDL on 20 CPUs (2026-12-09), as long as the wide run of `tb_fpu_unit`, its longest run, takes |
| `make lint` | vsg on every VHDL file, with the rules of CODING_STYLE.md. | seconds |
| `make formal` | The SymbiYosys jobs of `formal/` ([The formal checks](#the-formal-checks)). | 29 minutes on 20 CPUs at the release check of `V3.3` (2026-12-10), most of it the debug link's `cover`, and 31 in CI (2026-12-12); the FPU's `prove_stack` runs beside it, 24 minutes there and 12 alone (2026-11-14) |
| `make timing` | Vivado on the pipelined core alone, out of context, with `UNIT=fpu` on the FPU, with `UNIT=opm` on the sound, with `UNIT=pcm` on its sample player, or with `UNIT=random`, `eth_regs`, or `sd_regs` on one of those devices ([Timing](#timing)). | 3 minutes, 2 for the sound, the player, or a device |
| `make timing-spread` | `make timing` in seven variants at once, and the least, median, and most of each slack: seven counts of breakpoints and watchpoints, or with `UNIT=fpu` seven orders of the FPU's functions in its ROM ([Timing](#timing)). | 4 minutes on 20 CPUs, 9 with `FLOW=timing` (2026-11-25); for the FPU 4 and 5 (2026-11-26) |
| `make programs` | The runtime's and the translator's test programs, and random modules of `translator/test/fuzz.py`, on `CORE`; `SHARD=I/N` runs the Ith of N shares. | 7 minutes on the pipelined core in nvc on 20 CPUs (2026-11-14), and 15 and 24 on the two cores in CI; several times longer in GHDL |
| `make random` | More random programs, with `RANDOM_SEEDS`, `RANDOM_STEPS`, and `RANDOM_STALL`. | |
| `make random-sweep` | Seeds 1 to `RANDOM_LAST` (1000) of `make random` on each core of `CORES`. | 4 minutes |
| `make typecheck` | mypy on the Python scripts. | seconds |

`CORE` is `pipeline` by default, or `multicycle`, and `CORES` both.

`SIM=nvc` runs the simulations in [nvc](https://www.nickg.me.uk/nvc/)
instead, tested with nvc 1.20 locally and 1.23.0 in CI. Its traces are byte for byte those of
GHDL, and it is several times faster on the long runs (`make programs`
and the benchmark in `bench/`). On short runs it is slower, because its
compiler takes about a second of CPU time on each. GHDL is still needed for
the synthesis check of `make test` and for `make formal`. The top-level
`make slow` runs in nvc.
[sim.mk](sim.mk) holds the commands of both: nvc analyzes into
`build/nvc`, and elaborates each run in memory. `make analyze` analyzes
for `SIM`.

`make test` builds the emulator, analyzes the VHDL, checks that GHDL can
synthesize both cores, the math unit, the FPU and its arithmetic unit,
the sound and its sample player, the performance counters, the clock of the time of day, the word of
random numbers, the fetch statistics, the data bus decoder, the debug link, the SD card
controller, the network station, and the port for Ethernet frames
(`ghdl --synth`), and runs the tests, those of the cores once for each
core. Everything it makes goes in `build/`.
`make clean` removes it.

The runs go in parallel, one per CPU, or as many as `-j` gives, and
their PASS and FAIL lines come in the order they finish. `make programs`
runs many simulations, from a pool of threads in `test/programs.py`.
Under make, each of those simulations takes a token from make's jobserver first
(`test/core_runs.py`), so that all of them and make's own runs together
stay within `-j`, also under the top-level `make test`. Each run leaves
its files in a directory of its own, `build/run/GROUP/NAME`, where GROUP
is `unit`, `trace`, or the core: for a run on a core, the core's trace
and output in `core.out`, the emulator's in `core.expected`, and the
simulator's messages in `core.log`. `make run/pipeline/NAME` repeats one run, for
example `make run/pipeline/hazard_stall`.

`make lint` checks the style of every VHDL file against
[CODING_STYLE.md](CODING_STYLE.md), as far as
[vsg](https://vhdl-style-guide.readthedocs.io/) can, with the rules in
[vsg.yml](vsg.yml). It needs `pip install vsg==3.35.0`, the version CI uses. It fails on errors and only
warns about lines over 100 columns.

## Integrating the core

Both cores have the same ports, but for the pipelined core's `stats_o`,
and the same five generics, and the pipelined core a sixth, for a
formal check alone: a system instantiates `pipeline` of
`src/pipeline.vhd`, or `multicycle` of `src/multicycle.vhd`, with these.

| Generic | Default | What it is |
|---|---|---|
| `G_FORMAL` | `false` | Adds the invariants that a formal proof needs ([The formal checks](#the-formal-checks)). A system leaves it false. |
| `G_BREAKS` | 0 | The number of breakpoints, 0 to 8 (DEBUG.md §6). |
| `G_WATCHES` | 0 | The number of watchpoints, 0 to 4 (DEBUG.md §6). |
| `G_MAP_BASE`, `G_MAP_MASK` | 0, 0 | The words whose write changes the memory map (ISA.md §8.2): the addresses A with A AND `G_MAP_MASK` = `G_MAP_BASE`. The pipelined core flushes and refetches after a store to one (MICROARCH.md §5.5). A mask of 0 names none. The multi-cycle core ignores them. `make timing` sets one register, `0xFFFFFF9D`, and all ones, as NiceMonMEGA65 built the core in its `V3.2` to `V3.5`. |
| `G_PAUSED` | `false` | The pipelined core only: the reset leaves the core paused, as a pause on `pause_i` does, for the `bmc_paused` task of `formal/pipeline.sby`. A system leaves it false. |

| Port | What it is |
|---|---|
| `clk_i`, `rst_i` | The clock, and the reset, synchronous and active high. |
| `ibus_cyc_o`, `ibus_stb_o`, `ibus_stall_i`, `ibus_ack_i`, `ibus_addr_o`, `ibus_data_i` | The instruction bus: a pipelined Wishbone B4 master, read only, 64 bits wide. The address names a pair of words, 2a and 2a + 1, with word 2a in bits 31..0 ([The memory model](#the-memory-model)). |
| `dbus_cyc_o`, `dbus_stb_o`, `dbus_stall_i`, `dbus_ack_i`, `dbus_we_o`, `dbus_addr_o`, `dbus_data_o`, `dbus_data_i` | The data bus: a pipelined Wishbone B4 master, 32 bits wide, read and write. |
| `pause_i`, `paused_o` | A debugger's pause (below). |
| `brk_addr_i`, `brk_en_i` | The breakpoints of DEBUG.md §6: `G_BREAKS` addresses, a `t_brk_addrs` of `src/trace_pkg.vhd`, and one enable bit each (below). |
| `wch_addr_i`, `wch_en_i`, `wch_hit_o`, `wch_pc_o` | The watchpoints of DEBUG.md §6: `G_WATCHES` addresses, a `t_wch_addrs` of `src/trace_pkg.vhd`, and two enable bits each, of the reads and of the writes; and while paused, those that the step before the pause hit, and the address of that step (below). The inputs default to 0. |
| `reg_we_i`, `reg_idx_i`, `reg_data_i` | A write of a register while the core is paused, for a debugger (below). They default to 0. |
| `halted_o`, `halt_reason_o` | 1 once the core has halted and no bus cycle is open, and why, a `t_halt` of `src/trace_pkg.vhd` (below). |
| `instret_o` | 1 for one cycle for each completed instruction, for the instruction counter (DEVICES.md §3). |
| `regs_o` | R0 to R15 from the core's registers, a `t_regs`, for a monitor that shows them (below). |
| `retire_o` | One report per step, a `t_retire`, for the trace writer in simulation, and for the event counters (DEVICES.md §3), which read its `valid`, `skipped`, and `iw` (below). |
| `stats_o` | The pipelined core only: what the core did two cycles before, a `t_fetch_events` of `src/pipe_pkg.vhd`, for the fetch statistics. |

`halted_o` is 1 once the core has halted and no bus cycle is open: CYC
is 0 on both buses, so every ACK owed has come. Only reset restarts it.
The multi-cycle core has no bus cycle open once it has halted. The
pipelined core may still have requests in flight, and may make one more
in the cycle it halts, so it waits. A system may then take the buses
over, and no late ACK of the core reaches its other master.
doc/HISTORY.md says what `halted_o` waited for before. `tb_core` runs a few cycles
past the end of the trace, so that `p_check` in `src/pipeline.vhd` sees
the core halted.

`halt_reason_o` is the reason of the step that halted the core, a
`t_halt` of `src/trace_pkg.vhd`, while `halted_o` is 1, and `HALT_NONE`
before. A reset clears it. `halt_code` in `trace_pkg` gives its code in
DEBUG.md §6. So a system need not read the reason off `retire_o`.

`pause_i` and `paused_o` are for a debugger (MICROARCH.md §6.1). While
`pause_i` is 1, the core stops at the next step boundary. `paused_o` is
1 there once no bus cycle is open, as for `halted_o`. When `pause_i` is
0 while the core is paused, it goes on and runs one step, whatever
`pause_i` is then. So one cycle of `pause_i` = 0 while the core is paused runs exactly one step, and `paused_o`
drops for at least a cycle. A halted core ignores `pause_i`, and
`paused_o` stays 0, so a system that raises `pause_i` waits for `paused_o`
or `halted_o`. `pause_i` must come from a flip-flop, and must not depend
combinationally on the core's outputs. With `pause_i` held at 1 through a
reset, the core pauses before its first step. While the core is paused, a
system may read `regs_o` and write memory: the core fetches from R15
again when it goes on.

Both cores have the breakpoints of DEBUG.md §6 (MICROARCH.md §6.1): the
generic `G_BREAKS`, from 0 to 8, and the ports `brk_addr_i`, a
`t_brk_addrs` of `src/trace_pkg.vhd`, and `brk_en_i`, one bit each, from
flip-flops. Breakpoints from `G_BREAKS` up are ignored. A breakpoint
fires after the check for a pause, and the first step after a pause is
exempt. The multi-cycle
core compares R15 in `BOUNDARY`. The pipelined core compares the address
of each instruction in DECODE, and pauses on the flag in WRITE, so a
breakpoint written while it runs may miss an instruction that DECODE
holds already (ASSUMPTIONS.md, items 14 and 15). At a breakpoint the core
pauses, and stays paused until `pause_i` has been 1 and is 0 again. So a
system sees `paused_o` rise while `pause_i` is 0, raises `pause_i`, and
then goes on or steps as after any pause. It finds the breakpoint by R15
on `regs_o`. With `G_BREAKS` = 0, the core is the one without
breakpoints.

Both cores have the watchpoints of DEBUG.md §6 (MICROARCH.md §6.1) too:
the generic `G_WATCHES`, from 0 to 4, and the ports `wch_addr_i`, a
`t_wch_addrs`, and `wch_en_i`, two bits each, bit 2i for the reads of
watchpoint i and bit 2i + 1 for its writes, from flip-flops. Watchpoints
from `G_WATCHES` up are ignored. The core checks each data access
against them: the operand reads and the store. After a step that hits
one, the core pauses at the step boundary, before a pause request, and
stays paused as at a breakpoint. `wch_hit_o` has a bit set for each watchpoint that
the step hit, and `wch_pc_o` is the address of the step: R15 at its
start. Both hold while the core is paused, and the go on clears
`wch_hit_o`. While a watchpoint is enabled, the pipelined core holds
back the first data read of each instruction until the one before has
left WRITE, so it runs slower then. With `G_WATCHES` = 0, the core is the
one without watchpoints.

`reg_we_i`, `reg_idx_i`, and `reg_data_i` write a register for a debugger
(DEBUG.md §6, MICROARCH.md §6.1). In a cycle where the core is paused,
`pause_i` is 1, and `reg_we_i` is 1, the core writes `reg_data_i` into
the register `reg_idx_i`, as a register-direct write of an instruction
does: R0 stays 0, and R14 gets bit 24. No flags are computed. In every other cycle, the cycle in which `pause_i`
falls included, `reg_we_i` changes nothing. The write is on `regs_o` in
the next cycle, and the core goes on from a written R15. The ports come
from flip-flops, and default to 0, so a system without a debugger leaves
them open.

`regs_o` gives R0 to R15 from the core's registers, for a monitor that
shows them. In the cycle after a step is reported on `retire_o`, they are
the registers of that report. `tb_core` and the formal checks of both
cores' ports check that. `retire_o` is for the trace writer, in
simulation. A board reads three of its fields, `valid`, `skipped`, and
`iw`, for the event counters of `src/perf.vhd`, and nothing else of it:
in the pipelined core the report comes from WRITE's next state, before
the register, so a design that reads its registers adds WRITE's longest
paths to its own.

The pipelined core needs more of its system than the multi-cycle core. The
rules are in full in MICROARCH.md §8, and the formal checkers and the header
of `src/pipeline.vhd` rely on them:

- A slave sends its ACK in a later cycle than the one that accepts the
  request, in the order of the requests, only while CYC is high, and only
  for a request the core made. Reset the slaves with the core. The core drops
  CYC in the reset cycle, and an ACK with nothing pending is a range error in
  simulation.
- A store that the data bus accepts in cycle c is seen by an instruction
  fetch accepted in cycle c + 1 or later, so a write buffer may not hold
  a store back past a later fetch.
- Up to 8 instruction requests and 4 data requests are in flight. A slave
  that cannot take more raises STALL.
- `pause_i` comes from a flip-flop, and does not depend combinationally on
  the core's outputs. It feeds the flush, and the core's timing at
  100 MHz is tight. A system that
  raises it waits for `paused_o` or `halted_o`.

A system that maps the word of random numbers of DEVICES.md §15 builds
`src/random.vhd` beside the core, and feeds its `entropy_i` from its own
sources ([The word of random numbers](#the-word-of-random-numbers)). It
may show the raw sample of its source of noise at `NOISE`, `0xFFFFFF53`,
which reads 0 in `tb_core`, as on a system without a source.

### Timing

`make timing` runs Vivado on the pipelined core alone, out of context, as
[doc/review/pipeline-timing.md](../doc/review/pipeline-timing.md)
measures it ([timing.tcl](timing.tcl)): synthesis, placement, and routing
with a 10 ns clock. `BOARD` selects the part: `mega65` (the default,
`xc7a200tfbg484-2`) or `nexys4ddr` (`xc7a100tcsg324-1`). `FLOW` selects the
directives: `default`, or `timing`, those NiceMonMEGA65's Nexys4DDR build uses.
`PERIOD` sets the clock in ns, `BREAKS` the number of breakpoints,
`G_BREAKS`, 4 by default as on the boards, and `WATCHES` the number of
watchpoints, `G_WATCHES`, 4 by default. The core has no map register
(ISA.md §8.2), as on the boards. `MAP=1` gives it one, `0xFFFFFF9D`, in
`G_MAP_BASE` and `G_MAP_MASK`, to measure a change of that logic. The
reports go to `build/timing/BOARD-FLOW-BREAKS-WATCHES/`, with `-map`
after it for `MAP=1`, so that runs for several boards can go at once.
It prints the worst register-to-register path and leaves the 50 worst in
`timing.rpt`. It does the same for the paths from an input, in
`timing_in.rpt`, and to an output, in `timing_out.rpt`, but for `retire_o`
and `stats_o`: it does not see the paths into the event counters and the
fetch statistics, which read them on a board and are not in this build.
The delays outside the core are 0, so the slack of a path from an input
or to an output is the
time left to the system around the core: for the data bus, its address
decode, its block RAMs, and its read mux. Last, it prints
`timing_groups.rpt`: the endpoints with less than 1 ns of slack, counted by
the register or port they start from and the one they end at, with the
worst slack of each group. `timing_util.rpt` has what the unit takes:
the LUTs, the registers, the block RAMs, and the DSPs that this file
quotes.
`timing_ack.rpt` has the 5 worst paths from `dbus_ack_i` alone, since `rst_i`
can fill the 50 of `timing_in.rpt`.
It takes about 3 minutes with the default flow. `VIVADO` names the
executable, `/opt/Xilinx/2025.1/Vivado/bin/vivado` unless the environment
or the command line sets it.

`UNIT=fpu` runs the same on the FPU of DEVICES.md §11
([src/fpu.vhd](src/fpu.vhd) and [src/fpu_unit.vhd](src/fpu_unit.vhd)),
which a system builds beside the core, and whose paths the core's run
does not have (#172). `BREAKS` and `WATCHES` do not apply, and the reports
go to `build/timing/fpu-BOARD-FLOW/`. `ROTATE=n` builds the FPU with its
functions in another order in the ROM, the first n moved to the end
(`emulator/test/fpu_seq.py --vhdl --rotate n`), which changes their
addresses and nothing that the FPU does, with the reports in
`build/timing/fpu-BOARD-FLOW-rn/`. Its inputs are its Wishbone port,
whose requests come from the system's address decode, and its outputs go
to the system's read mux and to the core's stall. It has no
`timing_ack.rpt`.

`UNIT=opm` runs the same on the sound of DEVICES.md §12
([src/opm.vhd](src/opm.vhd) with [src/opm_engine.vhd](src/opm_engine.vhd)),
which a system builds beside the core too, with the reports in
`build/timing/opm-BOARD-FLOW/`. Its ports are those of the FPU, and its
outputs the samples too. It has no `timing-spread`. `UNIT=pcm` runs the
same on the sample player of DEVICES.md §12.7 ([src/pcm.vhd](src/pcm.vhd)),
with the reports in `build/timing/pcm-BOARD-FLOW/`.

`UNIT=random`, `UNIT=eth_regs`, and `UNIT=sd_regs` run the same on the
word of random numbers ([src/random.vhd](src/random.vhd)), the port for
Ethernet frames ([src/eth_regs.vhd](src/eth_regs.vhd)), and the SD card
controller ([src/sd_regs.vhd](src/sd_regs.vhd)), with the reports in
`build/timing/UNIT-BOARD-FLOW/`. They have NiceMonMEGA65's generics: 28
bits of entropy, and the block of the SD card's buffer at `0xFFFB0000`.
They have no `timing-spread` and no budget, as they are far from the
limit, and `release.py check` does not run them. On the MEGA65 on
2026-12-15, in the default flow:

| Unit | LUTs | Registers | Block RAM tiles | The unit | The inputs | The outputs |
|---|---|---|---|---|---|---|
| `random` | 145 | 303 | 0 | 5.327 ns | 8.278 ns | 7.958 ns |
| `eth_regs` | 363, 96 of them RAM | 128 | 3 | 2.789 ns | 3.011 ns | 5.034 ns |
| `sd_regs` | 148 | 161 | 2 | 5.786 ns | 6.815 ns | 4.632 ns |

At the end it judges the slacks against the budget of the unit and the
board, if they have one, in
[test/timing_budget.py](test/timing_budget.py), at a 10 ns clock:
the core alone must meet the clock, and the inputs and the outputs must
leave the system 1.5 and 2.2 ns (`mega65` only). The two come from the
slack of the ports inside NiceMonMEGA65 at `V1.0`, and keep about 0.2 ns of
it. The FPU must leave 1.0 ns on its own paths, as the system took 0.5 to
1 ns of them in NiceMonMEGA65's build, and the same 1.5 and 2.2 ns at its
ports. The sound and the sample player have the FPU's budget. It prints the result, writes `budget.json` beside the
reports, and says `MISSED` on a miss, but exits 0. `release.py check` puts
the result in its stamp, and no release waits for it.

One run cannot show a small change. Vivado gives the same result for the
same input, but a change elsewhere in the design moves the placement, and
the slacks with it. `make timing-spread` runs `make timing` for `BOARD` and
`FLOW` with seven counts of breakpoints and watchpoints, `4-0` to `4-4`,
`2-0`, and `2-4`, all at once, and prints the least, the median, and the
most of each slack, and how many runs met the budget. With `UNIT=fpu` the
seven variants are the FPU with its functions rotated by 0, 2, 4, 6, 8,
10, and 12 in its ROM (`ROTATE`). On the MEGA65 on 2027-01-01:

| MEGA65, 10 ns | core | inputs | outputs | budget met |
|---|---|---|---|---|
| `default` flow | 0.245, 0.426, 0.502 ns | 2.214, 2.565, 2.899 ns | 2.565, 2.968, 3.290 ns | 7 of 7 |
| `timing` flow | 0.035, 0.134, 0.249 ns | 1.602, 2.040, 3.008 ns | 2.358, 2.533, 2.899 ns | 7 of 7 |

So every variant meets the budget in both flows. The least margins are
in the `timing` flow: 0.035 ns on the core's own paths, in `4-2`, 0.102
ns at the inputs, in `2-0`, and 0.158 ns at the outputs, in `4-3`. The
variant of the boards, 4 of each, which `make timing` runs, leaves the
core 0.441 ns in the `default` flow and 0.196 ns in the `timing` flow.
The core takes 7286 LUTs and 3221 registers at the median of the
`default` flow.

With `MAP=1`, on the same day:

| MEGA65, 10 ns, `MAP=1` | core | inputs | outputs | budget met |
|---|---|---|---|---|
| `default` flow | −0.041, 0.108, 0.409 ns | 1.705, 2.425, 2.775 ns | 2.145, 2.876, 3.463 ns | 5 of 7 |
| `timing` flow | 0.065, 0.213, 0.341 ns | 1.328, 2.184, 2.513 ns | 2.196, 2.960, 3.180 ns | 5 of 7 |

The register costs the median of the core's own paths 0.318 ns in the
`default` flow, which is more than the range of the runs without it,
0.257 ns, and less than that of the runs with it, 0.450 ns. Every other
median moves by less than its range, and in the `timing` flow all three
are better with the register. So the gain of a core without it is not
clearly more than noise, and the budget is the same for both.

A change that moves a median by less than the range is noise. `SPREAD`
in `timing_budget.py` holds the ranges of the first table and of the FPU's
below, and its self-test in `make test` compares them with the tables.
`make timing` says when a miss is by less than one of them.

The FPU with `UNIT=fpu`, on 2026-12-09, with the start of a function in
a register (#194), X and Y in registers (#211), the reduction of a huge
argument of `SIN`, `COS`, and `TAN` (#185), the steps of the functions
as `emulator/test/fpu_seq.py` compiles them, a step that starts the
arithmetic unit itself, two steps of `DIV`, `SQRT`, and `FMOD` in a
cycle, a shift of any distance in a cycle, and a product 27 bits at a
time (#164):

| MEGA65, 10 ns | FPU | inputs | outputs | budget met |
|---|---|---|---|---|
| `default` flow | 0.255, 0.969, 1.151 ns | 8.106, 8.335, 8.471 ns | 7.958 ns in all | 3 of 7 |
| `timing` flow | 0.549, 0.856, 0.963 ns | 5.589, 6.316, 7.925 ns | 7.958 ns in all | 0 of 7 |

So the budget of 1.0 ns on the FPU's own paths lies inside the range of
the `default` flow, and 0.037 ns above that of the `timing` flow. The
start of a function comes from a register, so the order
of the functions does not decide the slack. X and Y are registers that
follow each change of the stack, and the stack's RAM is read only at
addresses from registers. doc/HISTORY.md has the figures of the FPU
before each of these.

The worst path differs from run to run. In these 14 runs it is the
subtraction of `ADD` and `SUB` in the arithmetic unit in 4, from the
accumulator `acc_r` through 15 carry blocks to the enable of the
result's register `res_r`: in 3 of the `default` flow, with 0.255,
0.890, and 0.926 ns, and in 1 of the `timing` flow. It is the path to
look at first if the FPU's timing gets tight (#164). In 6 runs the worst
path ends at X, from the ROM of the steps, the command's number, or the
state, in 2 at the write data of the stack's RAM, and in 2 at another
register of the FPU.

What a system may add to the core's ports, from `make timing` at 2026-11-25
(`timing` and `default` flows, one run each, so each figure may be off by a
nanosecond, as above). The slack is the time left to the system at
the clock of the first column:

| Clock and part | `dbus_ack_i` | `instret_o` |
|---|---|---|
| 100 MHz, MEGA65 (-2) | 3.0 to 3.2 ns | 1.3 to 2.2 ns |
| 100 MHz, Nexys4DDR (-1) | 2.1 to 2.5 ns | 0.6 to 0.8 ns |
| 90 MHz, Nexys4DDR (-1) | 3.5 to 3.9 ns | 1.9 ns |

The fetch statistics of #125 took 0.9 ns from `dbus_ack_i` in the
`timing` flow on the MEGA65, below the 1.5 ns of the budget. Since #141,
WRITE reports what it does without the ACK of the cycle, and the
pipeline classifies the cycle a cycle later, which wins back most of it.

- `instret_o` has the least. It comes from WRITE's retire, and the counters
  of DEVICES.md §3 must see it in that cycle (MICROARCH.md §8), so a system
  should not register it without changing that rule.
- `dbus_ack_i` goes into WRITE's retire and so into FETCH, through 9 LUT
  levels. A system should drive it from a register, or from little logic,
  not from an address decode and a wait-state mux.
- A store leaves DBUS's register. `dbus_addr_o` and
  `dbus_data_o` have 2.7 ns or more in every run (the least is
  `dbus_data_o` on the Nexys4DDR at 100 MHz), and half have 4 ns or more. Read data goes
  into WRITE only for a register write.
- At 90 MHz on the Nexys4DDR the core alone still fails by 0.2 to 0.3 ns,
  on paths inside it (FETCH's read pointer into its head, and WRITE into
  its own enables), but
  NiceMonMEGA65 meets 90 MHz in the system ([pipeline-timing.md](../doc/review/pipeline-timing.md),
  In the system).

## The multi-cycle core

`multicycle` runs one instruction at a time, in the order of ISA.md §5. It is meant to be simple and obviously
right, not fast: an instruction takes about ten cycles.

| State | What it does |
|---|---|
| `BOUNDARY` | Pauses while `pause_i` is 1, stops at a breakpoint, or starts an instruction. |
| `FETCH` | Reads the instruction word, then each constant word, and increments R15 after each. A quick instruction (ISA.md §5.4) has its constant in its word, and runs from here on as the instruction it stands for. |
| `COND` | Tests the condition, and runs a control instruction: a jump or a call of one word, or a halt. A call's push waits in `DEST_WAIT`. |
| `SRC` | Evaluates s0, then s1, with their side effects. |
| `MOD33` | For `C<C` and `C>C` only, reduces the count mod 33. |
| `EXEC` | Computes the result, writes the destination, and updates the flags. |
| `DEST_ADJ` | For a register destination with mode 001 or 010 only, steps the register after the result. |
| `RETIRE` | Reports the step on `retire_o`. |
| `FETCH_WAIT`, `SRC_WAIT`, `DEST_WAIT` | Wait for the ACK of the read that `FETCH` or `SRC` issued, or of the store that `EXEC` issued. |
| `PAUSED` | Waits while `pause_i` is 1, and after a breakpoint until `pause_i` has been 1, then goes back to `BOUNDARY` for one step (MICROARCH.md §6.1). |
| `HALTED` | Entered from `RETIRE` when the step halted. Only reset leaves it. |

It has the two Wishbone ports of the memory model: a read-only instruction
bus and a data bus. The instruction bus is 64 bits wide, as MICROARCH.md §1
requires of both cores. The core still reads one word at a time: it reads
the pair that holds the word at R15, and keeps the half that bit 0 of R15
selects. Each access waits for its ACK before the core moves on.
So data accesses are exact and in program order (ISA.md §8.2), and a store
takes effect before the next instruction is fetched, which makes
self-modifying code work.

The registers are flip-flops. Every register write goes through one function
that keeps R0 at 0 and bit 24 of R14 at 1 (ISA.md §4.3). The ALU and the
shifter are in `src/nice_pkg.vhd`. The shifter uses the
closed forms of ISA.md §5.2, and reduces the count mod 33 as MICROARCH.md
§7.3 describes, with a table for the last step. The reduced counts are
registers, set when s1 is known, and the mod 33 one in a state of its own.
That state and `DEST_ADJ` keep slow logic out of `EXEC`, so that the core
reaches 100 MHz on an Artix-7 (xc7a200t-2), at the cost of one more cycle
in a few instructions.

## The pipelined core

`pipeline` is the core of MICROARCH.md, a pipeline of four stages and a
data bus port, each an entity of its own:

| Stage | Where | What it does |
|---|---|---|
| FETCH | `pipe_fetch` | Reads pairs of words ahead on the instruction bus, several requests in flight, into a ring of 16 words. Presents the next four to DECODE. |
| DECODE | `pipe_decode` | Takes one whole instruction, with one more behind it, decodes its fields, and splits it into micro-operations, one per cycle (MICROARCH.md §4), with a skid register for one that PREPARE does not take. Turns a quick instruction into the one it stands for. Redirects FETCH at once for the jump and the call of one word, and `MOVE R15, c` and `ADD R15, R15, c` in their forms of two words, with condition "always", and for a conditional `JMPR` of one word or `ADD R15, R15, c` that goes back (MICROARCH.md §5.4). |
| PREPARE | `pipe_prepare` | Reads the registers and forms every operand value and address, reduces the shift count, tests the condition when it can, and issues the data reads. |
| WRITE | `pipe_write` | Computes, writes the registers and SR, issues the store, and runs the control instructions. Its one bypass is the value it wrote last. |
| DBUS | `pipe_dbus` | The data bus port, with the tags and the read data of the requests in flight, and the register from which a store goes onto the bus. |

`pipeline` connects the parts.
Each stage holds one item and passes it on when the next stage frees
itself. DECODE keeps a micro-operation that PREPARE does not take in a
skid register, so that its own registers do not wait on PREPARE. Each part keeps its state in registers, but some of the signals
between them are combinational, as each part's header lists: PREPARE
decides on a data read with WRITE's decisions of the same cycle, a flush
reaches every stage at once. Its stores go out from a register in DBUS,
a cycle later. In the best case one micro-operation retires each cycle.
`cputest` takes about 1.2 cycles per instruction on memory that never
stalls, and `hazard.nasm`, which is all hazards, 2.1. The benchmark of
[bench/](../bench/README.md) takes about 1.4 cycles per instruction
through nicewasm and 2.5 by hand; bench/README.md has the figures of
both cores, by phase. In `hand.nasm`, `vm` (5.4
cycles per instruction) ends each handler of three or four instructions
with a jump through a table, whose address PREPARE must wait for, since
the instruction before loads its index, and which flushes the pipeline;
`strings` (2.2) and `bst` (2.0) read the math unit right after writing
its operands.  `make -C bench compare` puts the estimate of
`bench/pipecycles.py` beside these cycles, phase by phase.

WRITE is the only stage that writes registers, and in order. PREPARE
reads them, one stage earlier, and forms the operand values and
addresses. A field that is the register the micro-operation in WRITE
writes takes the value WRITE wrote last, WRITE's one bypass; a field
that needs an adder on it, or a read address, waits a cycle
(ASSUMPTIONS.md, item 1; MICROARCH.md §7.4). Three rare cases take WRITE
two cycles: a destination adjusted by one, a jump to a computed target,
and a shift by a count that PREPARE cannot reduce, such as one from
memory or through an adder, which takes three for a rotation through C
(MICROARCH.md §7.3 and §7.4). `test/bubble.nasm`
measures what a jump costs, with the cycle counter on a memory that never
stalls: 7 cycles over a fall-through for a jump that WRITE resolves,
aligned or not, since its redirect reaches FETCH from a register, 2 for one that DECODE resolves, and one more for an
operation other than `MOVE` into R15. A backward conditional `ADD R15,
R15, offset`, which DECODE predicts taken, costs 2 when taken and 7 when
skipped (MICROARCH.md §5.4). The jumps and the call of one word cost the
same as the long forms: 2 for a `JMP` or a `CALL` that DECODE resolves, 7
for a conditional `JMP` that is taken, and 2 or 7 for a backward `JMPR`,
taken or skipped, with a cycle more when WRITE refetches from an odd
address. Its read of the counter before the
jump holds the stream up a cycle, which hides one cycle of the early
bubble, 3 in a stream of instructions without reads. It also measures four reads in a
row: WRITE takes read data from DBUS's FIFO, a cycle after its ACK,
unless it only goes into a register (MICROARCH.md §5.3), so four `ADD`s
from memory take 2 cycles more than four `MOVE`s.

The condition is tested once per instruction, in PREPARE if no older
micro-operation may still change SR, otherwise in WRITE. A data read waits
in PREPARE until the core is certain to run its instruction, as
MICROARCH.md §5.3 asks: the condition is true, the older micro-operation
in WRITE cannot jump, halt, or store into fetched code and has issued its
store, no pause can be taken first, and every older instruction is
counted on `instret_o`. Stores leave from WRITE, through DBUS's
register. The ACKs
come back in order, and at most 4 data requests are in flight, so the
core needs the data bus decoder of `src/wb_dmux.vhd`, which `tb_core`
has.

When the pipelined core halts, `tb_core` prints the cycles from reset, and
those in which a data read waited only for its condition or for an older
micro-operation in WRITE that is not a store: rule 1 or 2 of MICROARCH.md
§5.3. A wait for a store, a pause, an operand, or the bus does not
count. It charges each wait to the micro-operation in PREPARE, and adds it
up when that goes on to WRITE or is dropped by a flush:

    Read waits: C cycles; went on: S for the condition, W for an older micro-operation; dropped: S, W

Reading early could save at most the waits that went on. `make core
CORE=pipeline` in `bench/` prints the line for the benchmark
([bench/README.md](../bench/README.md)), and `test/readwait.nasm` checks
it.

WRITE flushes the pipeline after a jump that DECODE did not resolve,
after a jump that DECODE predicted taken and that is skipped, after a
halt, and after a store into a word
fetched but not retired: the range of words that `pipe_fetch` holds or
will receive, and the instructions in DECODE's and PREPARE's registers
(MICROARCH.md §5.5).

A pause is taken in WRITE before an instruction, unless the instruction
has issued a data read. Then it is taken after it. It flushes the
pipeline, so that FETCH
waits at R15, and WRITE waits in `PAUSED_ST`. PREPARE issues no first data
read of a new instruction while `pause_i` is 1, but for the first step
after a pause (MICROARCH.md §5.3, rule 4). `instret_o`
counts an instruction in the cycle the bus accepts its last data read, or
when it retires if it reads nothing. So a read of `INSTR_LO` counts every
older instruction and not its own (DEVICES.md §3).

The core reports each step in the cycle it retires. Its process `p_check`
asserts, in simulation, the invariants that its design relies on.

## The data bus decoder

`wb_dmux` connects the core's data bus, a pipelined Wishbone master, to
`G_SLAVES` slaves. The instantiator decodes the address into `sel_i`, the
index of the slave, so the decoder holds no address map. In `tb_core`,
slave 0 is the memory model, the default slave, then come the math unit,
the performance counters, the fetch statistics, the SD card
controller, the network station, the port for Ethernet frames, the
clock of the time of day, the FPU, and the word of random numbers. CYC, WE, ADDR, and the write data
go to every slave directly.

The slaves answer at their own pace: the math unit holds the ACK of a read
for up to 65 cycles. So a request to one slave passes only while no other
slave owes an ACK, and otherwise the master sees STALL. All the requests
in flight then go to one slave, which answers them in order, and the ACK
and the read data come back from that slave. The decoder counts the ACKs
owed, up to `G_MAX_PENDING` (default 4), beyond which the master sees
STALL too. A request to another slave waits one cycle after the last ACK
it waits for, because the choice depends only on registers and the select,
not on that cycle's ACK.

STB and STALL pass combinationally, so the decoder adds no cycle of
latency: a store accepted in cycle c reaches the memory in cycle c,
before an instruction fetch accepted in cycle c + 1.

## The debug link

`debug_link` is the part of the debug link of DEBUG.md that needs no FPGA
primitive: a byte stream in and out, with valid and ready, so a board puts
a UART receiver and transmitter on it. Its header lists the ports and what
the board's bus must do for a link access: a link read of the console or
the read counter returns 0 and has no side effect, and a link write is
ignored. It holds the debug registers of §6 itself, takes R0 to R15 and the
halt as inputs, drives `hold_o`, `rom_hide_o`, and `pause_o`, takes
`paused_i`, and asks the board to
clear the memory with `clear_o` and `clear_done_i`. A write with bits 4 and
5 to a paused core is a step: `pause_o` drops for one cycle and rises
again, and the link does not own the memory until the core has paused or
halted again. The board stops the counters while the core is paused, and
not during a step. The clock of the time of day does not stop,
and a start, which resets the core, leaves it. While the processor runs, a read of R0 to
R15 returns `regs_i` of that cycle, and otherwise the copy of the last halt
or pause. The generic `G_HAS_ROM` is false on a system without a ROM:
bit 3 of the control register then reads 1 and takes no write, and
`rom_hide_o` is always 1. With the generic `G_BOOT_HELD`, a reset leaves
the processor held, where it otherwise runs, with the ROM shown.

While the processor is paused, a write of R1 to R15 pulses `reg_we_o` for
one cycle, with `reg_idx_o` and `reg_data_o`, which connect to the core's
`reg_we_i`, `reg_idx_i`, and `reg_data_i`. A read that follows returns the
new value at once. A `W` that reaches R0 to R15 while bit 4 reads 0 gets
`e04`, and writes none of its words (DEBUG.md §6).

The bits of the control register above bit 5 read 0 and take no write
(DEBUG.md §6). The reserved words, `0xFFFFFFD0`–`0xFFFFFFD3`,
`0xFFFFFFD7`, `0xFFFFFFDC`–`0xFFFFFFDF`, and `0xFFFFFFF7`, read 0 and
take no write.

The host's line ends with `rx_break_i`, a pulse for a UART break: `eoi_o`
rises, the link drops the host's console bytes, and the board's console
reads `0x200` once its buffer is empty, until the next start or a pulse of
`rx_resume_i`, which starts the line's input anew, as a new connection does
on a board that serves the link over TCP (DEBUG.md §7). A resume wins over
a break in the same cycle, and changes nothing else. A board without
connections leaves the port open.

`rx_flow_i` says that the transport has flow control, as TCP has. While it
is high, a console byte that finds `free_i` at 0 waits for room, for up to
`G_WAIT` cycles, 50 ms by default, and the link holds `rx_ready_o` low
meanwhile. A byte that gets no room is lost with `o`, and after that `o`
the bytes that find the buffer full are lost at once, until it has room
(DEBUG.md §1). A UART leaves the port open, at 0, and its bytes are lost
at once, as before.

The side port, `side_valid_i` to `side_data_o`, is a second client of the
debug registers and the memory, word by word, for a debugger inside the
system (DEBUG.md §3). Its request is held until `side_done_o`, with
`side_err_o` for a word that is not a debug register while the processor
runs, or a write of R0 to R15 while it is not paused (contract g of the
header). The host's words go first. A board without
a side client leaves the port open: its inputs default to 0.

The generic `G_BREAKS`, from 0 to 8, gives the link the breakpoints of
DEBUG.md §6. It holds their enable bits and addresses, and drives them to
the core on `brk_en_o` and `brk_addr_o`, which connect to the core's
`brk_en_i` and `brk_addr_i`, with the same `G_BREAKS` on both. When the
core pauses on its own, with `pause_o` low, the link raises `pause_o`, so
the stop is a pause like any other. At every pause it compares R15 with the
enabled breakpoints, sends `x` with the lowest number that matches, or `p`,
and keeps the number in the stop register until the core goes on, steps, or
starts. A reset clears the breakpoints. A hold, a start, and a clear keep
them.

The generic `G_WATCHES`, from 0 to 4, gives the link the watchpoints of
DEBUG.md §6 in the same way: their enable bits and addresses go to the
core on `wch_en_o` and `wch_addr_o`, and the core's `wch_hit_o` and
`wch_pc_o` come back on `wch_hit_i` and `wch_pc_i`, with the same
`G_WATCHES` on both. When the core pauses with a bit of `wch_hit_i` set,
the link sends `w` with the lowest number that hit, ahead of a
breakpoint, keeps it in the stop register with bit 9, and keeps
`wch_pc_i` for the word `0xFFFFFFD6`, until the core goes on, steps, or
starts. A reset clears the watchpoints. A board without them leaves
`wch_hit_i` and `wch_pc_i` open.
`formal/debug_link.sby` proves its ports and the guarantees of its
header (The formal checks).

## The memory model

`wb_mem` holds all 2³² words sparsely, as the emulator does, and loads a
`.bin` file (ISA.md §10.4) at time 0. A word never written reads 0.
It has the byte windows of DEVICES.md §9, as the emulator does, so a data
access at `0x10000000`–`0x5FFFFFFF` reaches a word, a byte, or a
halfword of the first 64M words, and an instruction fetch there reads 0.

It has a read-only Wishbone port for the instruction bus and a read-write
port for the data bus. The instruction port is 64 bits wide. Its address a
names the aligned pair of words 2a and 2a + 1, and it returns word 2a in
bits 31..0 and word 2a + 1 in bits 63..32. The data port is 32 bits wide.
Both are pipelined Wishbone slaves that acknowledge each request in the
cycle after they accept it, never later, so a delayed ACK reaches the core
only in the formal jobs, which let a slave answer at any pace. By default they never stall. The generic
`G_STALL` makes each port stall in that percentage of the cycles, at
random, from the seed `G_SEED`, so that the tests check that the core
waits for a request to be accepted. When both ports reach one word in one
cycle, the instruction port reads the old value.

## The console

The I/O range follows ISA.md §8.3. The instruction port reads 0 there. The
console is at `0xFFFFFF00`. A write sends bits 7..0 to the trace writer in
the cycle the write is accepted, and stores nothing. A read returns `0x100`
plus the next byte of the file that the generic `G_INPUT_FILE` names, and
`0x200` after its end, as the emulator's `--input` does. Without the
generic there is no input, and every read returns `0x200`, as for the
emulator with stdin from `/dev/null`. `tb_core` passes its own
`G_INPUT_FILE` on, and `make test` runs the emulator's `input` probe
with `emulator/test/input.txt`.
The read counter is at `0xFFFFFF01`, as in the emulator. A data read returns
the number of data reads of it since the last write, and a write sets that
number. The rest of the I/O range is plain memory, as in the emulator.

## The math unit

`mpu` is the math unit of DEVICES.md §2. Offsets 0 to 15 hold A, B, the
signed and unsigned products, quotients, and remainders of A and B, and
the bit counts of A. Offsets 16 to 31 hold the 64-bit C and D, the signed
and unsigned quotients and remainders of C and D, and the square root of
C and its remainder. It is a pipelined Wishbone slave with
a 5-bit address. The bus decoder selects it for `0xFFFFFF20`–`0xFFFFFF3F`
and passes address bits 4..0 as the offset.

A write to A or B starts a computation. A multiplier, which takes two
cycles, and two restoring dividers run side by side: one divider for
A / B, and one for |A| / |B|. Synthesis can map the multiplier to DSP
blocks. A divider computes one quotient bit per cycle, but skips 8 at once
when it can tell that they are all 0, so it takes 33 cycles at most, and
fewer for a small dividend or a large divisor. The signed
results are formed from those, as the header of `src/mpu.vhd` explains.
The bit counts are registered from A in every cycle, and a read of one
waits as a product does. A write to C or D starts the same computation
with two 64-bit dividers, which takes 65 cycles at most, and the square
root of C, which takes 2 bits of C in each step and so 33 cycles. The
two halves run independently.

A read of a result while the unit that computes it runs is accepted, then
STALL stays high and ACK waits until the result is ready. Reads of A, B, and the spare
words, and all writes, are acknowledged in the next cycle. Writes to the
result words and the spare words are ignored. `formal/mpu.sby` proves
the port, the waits, the quotients and remainders for every pair of
operands, the bit counts for every A, the square root for every C, and
that a product is never stale; the signed product's
correction is proven by hand, and `tb_mpu` checks the products' values
(The formal checks below).

## The floating-point unit

`fpu` is the FPU of DEVICES.md §11, a stack of 16 binary64 values that a
program pushes, commands, and reads, with its arithmetic unit `fpu_unit`
inside it, the package `fpu_pkg`, and the package `fpu_seq_pkg`, the
ROMs of the functions. Offsets 0 to 7 hold `FPU_X_LO`,
`FPU_X_HI`, `FPU_X_S`, `FPU_X_W`, `FPU_CMD`, `FPU_STATUS`, and `FPU_REL`,
and a word that reads 0. It is a pipelined Wishbone slave with a 3-bit
address. The bus decoder selects it for `0xFFFFFF88`–`0xFFFFFF8F` and
passes address bits 2..0 as the offset.

It takes each request into a register as it comes, so that none of its
logic follows the system's address decode, and serves it in the next
cycle at the earliest, with its ACK in the cycle after: two cycles after
it was accepted. A command runs after its write is served, and while it
runs the FPU serves no request but a read of `FPU_CMD`. A request that
waits holds STALL high, one more is taken behind it, and they are served
and acknowledged in order. A read of `FPU_X_S` or `FPU_X_W` is an
operation of the arithmetic unit, and is acknowledged when it ends. The
header of `src/fpu.vhd` explains the sequences of the commands.

The functions of DEVICES.md §11.3 run on a microcode engine in
`fpu.vhd`. Their steps are in a ROM, and the constants of their `K` and
`KX` steps in a second, both in `src/fpu_seq_pkg.vhd`, which
`emulator/test/fpu_seq.py --vhdl` writes from the programs that the model
and the emulator run. `make test` checks that it is current
(`make seqcheck`). A step that is a command runs the states of that
command, so that a function gives the bits of the model by construction
of its steps. The ROM reads a step ahead, so `PUT`, `POLE`, and a `JZ`
that does not jump take a cycle, a jump, a `K`, or a command of the stack
two, a `KX` three, as it pops the entry's number first, and a command that the arithmetic unit computes pushes its result
in the cycle the unit ends (#164). Two bits of a step mark a command that
the unit computes from its operands as they are, `ADD`, `SUB`, `MUL`,
`DIV`, `XMUL`, `SQRT`, `TRUNC`, `NEAREST`, `ITOF`, `GETEXP`, or
`GETMANT`, and how many operands it has: the engine pops them and starts
the unit in the cycle that reads the step, where a command written to
`FPU_CMD` takes two cycles more to check its word and to pop. `NEG` and
`ABS` push their result in the cycle that forms it, and so do `MIN`,
`MAX`, and `CMP` of operands that are not NaNs. The unit ends an
operation in the cycle after the one that forms its result, goes from
unpacking straight to the operation if no operand is subnormal, and
skips the state that shifts a subnormal result where there is nothing
to shift. It multiplies by 27 bits of an operand at a time, two
products for the 53 bits of a significand, which synthesis maps to DSP
blocks. Every cycle forms the product of the lowest 27 bits, from
registers, so the first product is formed while the unit still chooses
the states of the operation, and the second while the first is added.
For `XMUL` it multiplies once: the error comes from the
product it still has. It takes two steps of `DIV` or `SQRT` in a cycle,
two bits of the quotient or of the root. It forms the results of the
second step for both values of the first bit beside the first step, all
from registers, so that no step waits for the one before it, and takes
a step more first where the number of steps is odd. `FMOD` takes its
steps, one for each bit of the difference of the exponents, as `DIV`
does and with its logic, two in a cycle, and one alone where their
number is odd. It shifts its accumulator by any distance in a cycle. To
the right, one shifter serves the alignment of `ADD` and `SUB`, which
have the smaller operand there, the conversions to an integer, and a
subnormal result. To the left, it normalizes by one bit at once, and by
more in the cycle after, by the number of zero bits above the top bit,
which a register holds from the cycle before, so that the count and the
shift do not wait for each other. Only the significand of a subnormal
operand is shifted 16, 4, or 1 bit in a cycle.

So the FPU holds a request for as long as a command runs, up to some
3700 cycles for `TAN` of a huge argument, the longest. A pause and a
step of the debug link wait that long, and so must a watchdog of the
system:
`tb_core`'s waits 10000 cycles for a step. Its reset is that of a start
of the processor, as `tb_core` gives it, so that a start over the debug
link empties the stack, clears the flags, and ends a command (DEBUG.md
§6).

The most cycles of each command in `tb_fpu` on 2026-12-09, the most of
its shares, from its request to the ACK of the read of `FPU_STATUS`
after it, which adds some 6 (What the tests check):

| Commands | Cycles at most |
|---|---|
| The commands of the stack, `NEG`, `ABS`, `MIN`, `MAX`, `SIGN`, `CMP`, `CHOP`, `CONST`, and a number that is not a command | 8 |
| `ITOF`, `UTOF`, `FTOI`, `FTOU`, `GETEXP`, and `GETMANT` | 13 to 21 |
| `ADD`, `SUB`, and `MUL` | 26, 26, and 27 |
| `FLOOR`, `CEIL`, `TRUNC`, `NEAREST`, `ROUND`, `ROUND32`, `FROMBCD`, and `SCALE2` | 19 to 33 |
| `AND`, `OR`, `XOR`, `NOT`, `SHL`, and `SHR` | 35 to 37 |
| `DIV` and `SQRT` | 51 and 47 |
| `XMUL` | 50 |
| `ISQRT` | 58 |
| `IDIV` and `MOD` | 65 and 64 |
| `SCALE10` | 795 |
| `FMOD` | 1066 |
| `DIGITS` | 2111 |
| `SIN` and `COS` | 3418 and 3460 |
| `TAN` | 3694 |
| `ASIN` and `ACOS` | 620 and 527 |
| `ATAN` and `ATAN2` | 511 and 752 |
| `LN`, `LOG2`, and `LOG10` | 514, 626, and 662 |
| `EXP` and `POW2` | 465 and 579 |
| `POW` | 1716 |
| `HYPOT` | 321 |

`make timing UNIT=fpu` places the FPU alone, out of context
([Timing](#timing)). On the MEGA65, with all the functions of
DEVICES.md §11.3 (#182), it leaves +0.969 ns on its own paths with the
default flow, where the budget is 1.0 ns, and +8.469 ns at its inputs
and +7.958 ns at its outputs; with the timing flow, it leaves +0.874 ns.
One run is no measure of the FPU: the medians of
`make timing-spread UNIT=fpu` are 0.969 and 0.856 ns
([Timing](#timing)). It takes 11029 LUTs, 2949 registers, 8 DSPs, 6 of
them for the product of 53 by 27 bits, and
5.5 block RAMs, the ROMs of the functions and their constants: more
LUTs than the pipelined core.

`tb_fpu_unit` checks the arithmetic unit, and `tb_fpu` the FPU, against
the model of `emulator/test/fpu_model.py` (What the tests check), and
`formal/fpu.sby` proves its port for every command and its stack against
a model, with a free stand-in for the arithmetic unit (The formal
checks).

## The sound

`opm` is the sound of DEVICES.md §12, an FM synthesizer whose registers
are the YM2151's, with a FIFO of 64 writes. Offset 0 is `OPM_WRITE`,
offset 1 `OPM_STATUS`, and offsets 2 to 7 read 0. It is a pipelined
Wishbone slave with a 3-bit address. The bus decoder passes address
bits 2..0 of `0xFFFFFF08`–`0xFFFFFF0F` as the offset. Beside the sample
player it selects the sound for offsets 0 and 1 alone (The sample
player), and on a system without the player for all eight.
The generic `G_CLK_HZ`, the frequency of its clock, sets the rate of the
samples. Each sample comes out on `sample_valid_o`, high for one cycle,
with `sample_left_o` and `sample_right_o`, signed: the mixer and the
conversion to an output's rate are the system's.

It acknowledges each request in the cycle after it accepts it, but a
write of `OPM_WRITE` while the FIFO is full. That one holds STALL high
until a sample takes a write from the FIFO, up to one sample's time,
1788 cycles at 100 MHz. A pause and a step of the debug link wait that
long. Its reset is that of a start of the processor, as for the FPU, so
that a start over the debug link empties the FIFO and silences the
sound (DEVICES.md §12.3). A write of `OPM_STATUS` with bit 31 set does
the same: it empties the FIFO at the end of the cycle that accepts it,
so that a write of `OPM_WRITE` in the next cycle goes into the empty
FIFO, and resets the sample clock and the engine at the end of the next
cycle. A sample that the engine computes then is not given. The FIFO is
distributed RAM, which its attribute `ram_style` asks for: synthesis
would take a block RAM for it otherwise.

`opm_engine` computes the samples, one step at a time, in the order of
the model, `emulator/test/opm_model.py`, so that it gives its samples
bit for bit. It takes at most 422 cycles for a sample, so `G_CLK_HZ` must be
at least 24 MHz. It may be at most 268 MHz, so that 64 times it, and
3579545 more, fit the 34 bits of the sample clock's accumulator. The
range of the generic says both, so a clock outside it does not
elaborate. After a reset the engine writes its RAMs an entry at a time,
in 256 cycles, with `ready_o` low, which ends before the first sample is
due at any clock of the range. The header of `src/opm_engine.vhd` explains how the engine
computes a sample. The engine
starts from [github.com/MJoergen/ym2151](https://github.com/MJoergen/ym2151)
(MIT): the registers in a RAM for each range, as its configurator keeps
them, and the sine and the exponent in ROMs. Its pipeline of one slot in
each of the chip's clocks is not kept, as the model computes the
operators channel by channel. The tables are in `src/opm_tables_pkg.vhd`,
which `emulator/test/opm_tables.py --vhdl` writes from the model's, and
`make test` checks that it is current (`make opmcheck`).

`make timing UNIT=opm` places the sound alone, out of context
([Timing](#timing)). On the MEGA65 with the default flow, on 2026-11-29,
it leaves +2.552 ns on its own paths, +5.039 ns at its inputs, and
+7.958 ns at its outputs. It takes 1451 LUTs, 172 of them distributed
RAM, 774 registers, 3 block RAMs of 18 Kb, and 1 DSP: the ROMs of the
sine, of the exponential, and of the phase steps, and the multiplier of
the phase step.

`tb_opm` checks it against the vectors of the model (What the tests check),
and `formal/opm.sby` proves its port and its FIFO, with free stand-ins
for the sample clock and the engine (The formal checks). The generic
`G_FIFO_BITS`, 6 by default, gives the FIFO 2 ** `G_FIFO_BITS` writes:
DEVICES.md §12.3 wants 64, and the job's covers take 4. `G_FORMAL`
puts the stand-ins in and adds the properties. A system leaves both as
they are.

## The sample player

`pcm` is the sample player of DEVICES.md §12.7, a FIFO of 4096 stereo
samples in a block RAM, played at the rate that a program sets. Offset 2
is `PCM_DATA`, offset 3 `PCM_RATE`, offset 4 `PCM_STATUS`, and the other
offsets read 0. It is a pipelined Wishbone slave with a 3-bit address,
as the sound is: the bus decoder selects the sound for offsets 0 and 1
of `0xFFFFFF08`–`0xFFFFFF0F`, and the player for offsets 2 to 7. The
generic `G_CLK_HZ`, from 1 to 268 MHz, is the frequency of its clock.
While the rate is not 0, it adds the rate to an accumulator in each
cycle, and plays a sample each time the sum reaches `G_CLK_HZ`. The
sample comes out a cycle later on `sample_valid_o`, high for one cycle,
with `sample_left_o` and `sample_right_o`, signed, an underrun's 0
included. The mixer and the conversion to an output's rate are the
system's.

It acknowledges each request in the cycle after it accepts it, but a
write of `PCM_DATA` while the FIFO is full and the rate is not 0. That
one holds STALL high until a sample takes one from the FIFO, up to one
sample's time, 100000 cycles at 100 MHz and 1000 Hz. A pause and a step
of the debug link wait that long, and so must a watchdog of the system:
it is the longest hold of any device, 27 times the FPU's longest
command. Its reset is that of a start of the
processor, as for the sound. A write of `PCM_STATUS` with bit 31 set
resets it in the same way, at the end of the cycle that accepts it, and
is acknowledged in the next: a sample due in that cycle is not played,
and a write of `PCM_DATA` in the next cycle goes into the empty FIFO.

`make timing UNIT=pcm` places it alone, out of context ([Timing](#timing)).
On the MEGA65 with the default flow, on 2026-11-27, it leaves +4.133 ns
on its own paths, +5.399 ns at its inputs, and +5.138 ns at its outputs.
It takes 184 LUTs, 137 registers, and 4 block RAMs of 36 Kb.

`tb_pcm` checks it (What the tests check), and `formal/pcm.sby` proves
its port and its FIFO (The formal checks). The generic `G_FIFO_BITS`,
12 by default, gives the FIFO 2 ** `G_FIFO_BITS` samples: DEVICES.md
§12.7 wants 4096, and the job's covers take 4. `G_FORMAL` adds the
properties. A system leaves both as they are.

## The performance counters

`perf` holds the performance counters of DEVICES.md §3: `CYCLE_LO` and
`CYCLE_HI` at offsets 0 and 1, `INSTR_LO` and `INSTR_HI` at 2 and 3, and
`TIME_LO` and `TIME_HI` at 4 and 5, and the event counters at `0x0A`–`0x11`:
data reads, stores, skips, and jumps, a low and a high word each. It
is a pipelined Wishbone slave with a 5-bit address. It never stalls, and it
acknowledges each request in the next cycle. The bus decoder selects it for
`0xFFFFFF40`–`0xFFFFFF5F`.

The cycle counter counts every clock cycle after reset in which `run_i` is
high. The instruction
counter counts the core's `instret_o`, which the multi-cycle core raises for
one cycle in `RETIRE` after each instruction. An instruction makes its data reads before its own `RETIRE`, so a
read of `INSTR_LO` returns the number of instructions before it, as DEVICES.md
§3 requires. A read of a low word copies its 64-bit counter into a
snapshot, and a read of the high word returns the snapshot's high word.

The event counters take the core's `retire_o` on `retire_i`, and the
core's own data bus on `dbus_stb_i`, `dbus_we_i`, and `dbus_stall_i`, not
the debug link's. A data read or a store counts in the cycle that the bus
accepts it. A step counts as a skip if it was skipped,
and else as a jump if it writes R15 (`writes_r15` of `nice_pkg`). A step
that halts is neither: only a control word halts, which ran and writes
no register. A read of a counter counts what came before it, as in the
emulator. The pipelined core counts an instruction with a data read on
`instret_o` before it reports it, but a skipped instruction makes no
read, so it is counted and reported in one cycle, and no younger read is
issued behind a write of R15 (MICROARCH.md §5.3, rule 2).

The microsecond counter counts in the cycles that the cycle counter counts.
An accumulator adds 1000000 in each of them. When the sum reaches the
generic `G_CLK_HZ`, the clock frequency in hertz, the counter counts a
microsecond and the accumulator keeps the sum less `G_CLK_HZ`. So it is
exact at 100 MHz, 90 MHz, or any frequency of 1 MHz or more, with one adder
and no divider. `G_CLK_HZ` defaults to 100 MHz, and a system with another
clock sets it.

The generic `G_RESET` sets the counters' value after reset. It is 0, as
DEVICES.md §3 requires, except in `tb_perf`, which starts near a wrap.
`formal/perf.sby` proves the port and the reads against a model of the
counters for every cycle, and its cover task starts near a wrap too.

## The clock of the time of day

`tod` holds the clock of DEVICES.md §10: `CLOCK_USEC`, `CLOCK_SEC_LO`,
`CLOCK_SEC_HI`, and `CLOCK_STATUS` at offsets 0 to 3. Its bus port is a
pipelined Wishbone slave with a 2-bit address. The clock's words,
`0xFFFFFF46`–`0xFFFFFF49`, lie inside the performance counters' block and
cross a boundary of four words, so the bus decoder compares bits 3..0 of
the address with 6 to 9 before the counters', and gives the clock bits
1..0 of the address xor `"10"`. With `G_CYCLE_COUNTER` false, `tb_core`
makes the four words memory instead, as the emulator's `--no-cycle-counter`
does.

It counts in every cycle, with an accumulator for the microseconds as
that of the microsecond counter, so it is exact for any `G_CLK_HZ` of 1 MHz
or more. It has no input for "the core is running": it runs on while the
core is held, paused, or halted. Its reset must be the reset of
the system, at power-up or when the FPGA is loaded, not the reset that a
start over the debug link gives the core, which must leave the clock.
`tb_core` has one reset for both.

## The word of random numbers

`random` holds `RANDOM` of DEVICES.md §15, the generator of random
numbers, with one word on its bus port, a pipelined Wishbone slave with
no address. It never stalls, and it acknowledges each request in the next
cycle. With `G_CYCLE_COUNTER` false, `tb_core` makes the word memory
instead, as the emulator's `--no-cycle-counter` does.

The generator is Trivium, the stream cipher of eSTREAM's hardware
portfolio, with 288 bits of state. It takes 32 steps of the cipher in
every cycle, from the load of the FPGA, and a read returns the 32 bits of
the key stream of the cycle that accepts it, the first in bit 0, or 1
for a word of 0. A read has no side effect, and a write is ignored.
Trivium uses no bit of its state until 66 steps after the bit changed, so
in the 32 steps of a cycle each new bit of the state, and each bit of the
word, is a function of a few bits of the state before the cycle, and the
logic of a bit is one or two LUTs deep. The worst path is three LUTs
deep, from the state to the test of the word for 0.
`make timing UNIT=random` places it alone, out of context, with 5.3 ns of
slack at 10 ns ([Timing](#timing)).

| Generic | Default | What it is |
|---|---|---|
| `G_ENTROPY_BITS` | 1 | The bits of `entropy_i`, 1 to 96. |

| Port | What it is |
|---|---|
| `clk_i`, `rst_i` | The clock, and the reset of the bus port, synchronous and active high. It drops an ACK owed, and leaves the generator. |
| `entropy_i` | One bit for each source of the system, synchronous to `clk_i`. |
| `wb_cyc_i`, `wb_stb_i`, `wb_stall_o`, `wb_ack_o`, `wb_we_i`, `wb_data_o` | The bus port. |

The generator has no reset. Its state starts at Trivium's initial state
for the key 0 and the IV 0 at the load of the FPGA, so a reset of the
system keeps what it has gathered. Bit i of `entropy_i` is XORed into
the new bit i / 3 of the register i mod 3 of the cipher in every cycle.
The generator steps in every cycle, so a source that is an event, a
frame received, a key, a byte of the UART, gives a pulse of one cycle,
which marks its own time, and a source of noise gives its sampled bit.
The system synchronizes the bits to the clock. Without a source, the
input is 0, and the words are the same after each load, so anyone with
the bitstream can compute them.

## The fetch statistics

`fetch_stats` holds the fetch statistics of MICROARCH.md §8.1. Its bus
port is a pipelined Wishbone slave with a 5-bit address, bits 4..0 of the
address, so `FS_CTRL` is at offset `0x00`, `FS_FLUSH` at `0x08`, and
`FS_CAUSE` at `0x10`. The bus decoder selects it for
`0xFFFFFF60`–`0xFFFFFF7F`.

It counts the events of a `t_fetch_events` (`src/pipe_pkg.vhd`), which the
pipelined core reports for each cycle on its port `stats_o`, two cycles
late, from registers: the stalls of both buses, a jump that DECODE redirects
FETCH for, a flush of WRITE and its cause, and the cause of the cycle.
`pipeline` finds the cause from what WRITE does (`why_o` of
`pipe_write`), or, when WRITE is empty, from why PREPARE held its
micro-operation in the cycle before (`why_o` of `pipe_prepare`), or else
from the last redirect whose target's first micro-operation has not
reached WRITE. `fwhy_o` of `pipe_write` is the cause of a flush. Nothing
else in the core uses these outputs. The multi-cycle core has no such
port, and `tb_core` gives the device `C_FETCH_EVENTS_NONE` with it, whose
cause is OTHER.

A cycle counts only while `run_i` is high, as in `perf`. A system drives it
with "the core is running", so that the counters stop while the core is
held, paused, or halted. It defaults to `'1'`. `tb_core` drives it with
`not paused_o and not halted_o`.

With the generic `G_ENABLE` false there are no counters, and every word
reads 0. `tb_core` passes its generic `G_FETCH_STATS` on to it.
`formal/fetch_stats.sby` proves the port, what each cycle does to the
counters, and the invariants that tie them, with and without `G_ENABLE`.

## The SD card controller

`sd_regs` holds the registers and the 512-byte buffer of the SD card
controller of DEVICES.md §5. Its bus port is a pipelined Wishbone slave with
a 4-bit address. The bus decoder selects it for `0xFFFFFFA0`–`0xFFFFFFAF`.
It makes the checks of a command that need no card, and passes the rest
to a protocol engine: `start_o` for one cycle, with the command, the slot,
and the sector, and the engine's `done_i` and error at the end, with the
card's size and type after Init. While a command runs, the buffer belongs
to the engine, a byte at a time, and `busy_o` is high. `present_i` and
`wp_i` give each slot's card detect and write protect switch, and the
generic `G_SLOTS` the number of slots. Reset lets a Write that runs finish,
and abandons any other command with `abort_o`.

The buffer is also the block of DEVICES.md §5, at `0xFFFB0000`–`0xFFFB007F`,
for a system that decodes it. Its request has the select `wb_buf_i` high
and the word's number on `wb_word_i`, 7 bits, and is acknowledged as a
register's. The generic `G_BUFFER` is the word that `SD_BUFFER` reads,
`0xFFFB0000` for such a system. A system without the block leaves the two
inputs and the generic at their defaults, `'0'`, 0, and 0: it has no
logic for the block, and its `SD_BUFFER` reads 0. With the block, the
buffer's address takes one
more input, the select, in front of its LUTs. `make timing UNIT=sd_regs`
places the unit with the block alone, out of context
([Timing](#timing)): it has 148 LUTs, against 141 without the block, and
the same registers and block RAM tiles. Its worst path runs from the
block RAM to `buf_data_o`, with 4.6 ns of slack at 10 ns.

With the generic `G_HOLD_ACK`, the ACK of a write to `SD_CSR` that starts
the engine waits until the command ends, with STALL high, so no access
sees busy 1, as in the emulator. `tb_core` sets it, with the engine
`sim/sd_sim.vhd`, which holds the images of its generics `G_SD0_FILE` and
`G_SD1_FILE` in memory and writes nothing back. `tb_core` decodes the
block of the buffer too, so the emulator needs no option for the trace
comparisons, and an instruction fetch from the block reads the memory
model's words there, which no store reaches, so 0, as in the emulator.
A board leaves it false,
as an Init may take hundreds of milliseconds, and adds its own engine.

## The network station

`net_regs` holds the registers of the network station of DEVICES.md §6.
Its bus port is a pipelined Wishbone slave with a 4-bit address, which
never stalls. The bus decoder selects it for `0xFFFFFFB0`–`0xFFFFFFBF`.
The IP and MAC addresses are registers, with their reset values, 0 and
the generic `G_MAC`, which is the 02:4E:49:43:45:00 of DEVICES.md §6
by default, on `ip_o` and `mac_o`, and `wr_o` is high for one cycle after a write to
one of them, so that a board's station can break a connection then. The
counts of frames and the status of the debug link over TCP are inputs,
which a board connects to its station. `tb_core` ties them to 0, as the
emulator without `--link` reads them. Its `rst_i` is the reset of the
system: a start of the processor leaves the station as it is.

## Ethernet frames

`eth_regs` holds the port for Ethernet frames of DEVICES.md §7: the 16
words, the queue, and the send buffer, a RAM of 512 words. The queue is
a RAM of 2048 words, 256 chunks of 8, with the frames one after the
other, each from a chunk of its own, and their lengths in a RAM of 256
by the first chunk of each frame. The window reads chunk head +
`ETH_CHUNK`, a sum of two registers, so no adder comes into the path of
the bus's address. The bus decoder selects the port for
`0xFFFFFFC0`–`0xFFFFFFCF`. A station writes a frame received with
`rx_start_i`, one `rx_we_i` per word, and `rx_done_i` with the length,
and writes words 0 and 1 of every frame. The port notes the free chunks
at `rx_start_i`, and writes the frame's words into those alone. It
reads the destination from words 0 and 1, and decides at `rx_done_i`
whether it takes the frame, drops and counts it, or keeps out a
broadcast while bit 3 of `ETH_CSR` is 1, so the station need not know
what the program wants. A frame enters the queue only when whole. A
frame that starts in the cycle of another's `rx_done_i` is not taken,
so a station starts a frame in a later cycle than the one before it
ends, and a release in the
cycle of `rx_start_i` counts for the next frame only. The proof holds
the first of the two, and `tb_eth_regs` the second. A
send raises `tx_start_o` with the length, the station reads the buffer
through `tx_addr_i` and `tx_data_o`, and `tx_done_i` ends it; `busy_o`
is high meanwhile. With `G_HOLD_ACK`,
the ACK of the write that enables the port waits for `enable_done_i`,
and that of a write that sends for `tx_done_i`. The simulation sets it, so
the frames of a file arrive at those writes, as in the emulator. Its
station is `sim/eth_sim.vhd`, which reads the frames of `G_IN_FILE`,
answers ARP and ping for the station's IP address as the emulator does,
and writes the frames sent to `G_OUT_FILE`, which `make test` compares
with the emulator's `--eth-out`. A board leaves `G_HOLD_ACK` false and
connects its station, which takes ARP, ping, and the link's TCP first.
`make timing UNIT=eth_regs` places the port alone, out of context
([Timing](#timing)). Its worst path runs from the head of the queue
through the RAM of lengths, with 2.8 ns of slack at 10 ns.

## The trace writer

The core reports each step in a `t_retire`: one instruction, skipped or
not. A report carries the address, the instruction word,
whether it was skipped, the register values after the step, the memory
write, and the halt reason. The rules the core must keep are in the header of
`src/trace_pkg.vhd`.

The writer prints each step in the emulator's trace format
([emulator/README.md](../emulator/README.md), Trace format). It compares the
register values with those of the step before, so the core reports values,
not register writes. For a skipped instruction it still compares them, with
R15 moved past the instruction, and prints any change, memory write, or
halt after `skipped`. The emulator never prints those there, so a core that
changes anything on a skipped instruction fails the comparison, even on the
last step of a run. Console bytes go into the same file, as they do in the
emulator's output. A core may report a step before the bus has accepted
its store, as the pipelined core does, so the line of a step that stored
to the console waits for its byte, and the lines after it and the end of
the run wait behind it. At a halt, or at the step limit `G_MAX_STEPS`, it prints
the emulator's last lines: the `Halted` or `Stopped` line and the registers.
Then it gives the emulator's exit status: 0 after `HALT`, 2 after the other
halts, and 3 at the step limit.

With `G_TRACE` false, it prints only the console output and the last lines,
like `niceemu` without `--trace`.

## What the tests check

`tb_mpu` checks every word of the math unit against `numeric_std`: for 23
corner cases and 2000 random pairs of A and B, and for 20 corner cases and
4000 random pairs of C and D. It counts the bits one at a time, and finds
the square root by a binary search that squares with `numeric_std`. It also checks that a read of a result waits
for the computation, exactly as long as it should, that a write restarts
it, that the two halves and the units in each do not wait for each other, that a write and a read in back-to-back cycles see
each other in order, and that reset clears the operands.

`tb_fpu_unit` checks the arithmetic unit of the FPU, `src/fpu_unit.vhd`,
against the model of the emulator, `emulator/test/fpu_model.py`, which
computes each result exactly with fractions. It runs three times. The small run
gives the unit a format of 4 bits of exponent and 3 of fraction, and a
short format of 3 and 2, and multiplies 1 bit at a time, four steps for
a product, so that it needs the shift of the operand between the steps,
which the two steps of the FPU do not. It checks every
operation on every operand or pair of operands of that format: 752750
results and their flags, with subnormals, overflow, ties, and every
distance between exponents. `MULERR` runs twice on a pair, the second
time after `MUL` of the pair and with `keep_i`, as `XMUL` of the FPU
runs it, so that the unit takes the product it has. ADD, SUB, MUL, DIV, and SQRT run again with
`short_i`, the S bit, which rounds the exact result once to the short
format, as the model's S forms do. The wide run gives it binary64, binary32,
and 27 bits, as in the FPU, and 3000 random operands or pairs of each
operation, drawn so that the special values, the subnormals, the limits
of the exponent, and close exponents come often. `make
run/fpu_unit/wide FPU_UNIT_WIDE=20000 FPU_UNIT_SEED=2` runs more.
The unit shifts its accumulator by any distance in a cycle, and its
shifters are those of the width, so the wide run ends with some 6900
lines that take each shift through every distance: the alignment of
`ADD` and `SUB`, with the bit that decides the rounding at each place
among the bits shifted out and among those that stay, a normalization
from each bit, a conversion to an integer and `INTEGRAL` at each
exponent, and a subnormal result at each distance.
After them come some 6100 lines for the multiplier, whose parts and
sums are those of the width too, `MUL` and then `MULERR` on its
product: 1 + 2^-j times 1 + 2^-k for every j and k of the fraction, so
that each bit of one operand meets each bit of the other alone, a
product that is a tie but for one bit below it, at each place, operands
of all ones, with one bit of 0 at each place, and a random operand
times each 1 + 2^-k. A product of random operands has many bits below
the result, so a fault in the logic that looks at those bits, the
sticky bit of `MUL` and the rounding and the zero of `MULERR`, shows
only where one of them is alone. The small format has no bit of a
product below its accumulator.
The odd run gives it a format of 3 bits of exponent and 4 of fraction,
and the short format of 3 and 2, and checks `DIV`, `FMOD`, and `SQRT` on
every operand or pair of operands: 197376 results. The unit takes two
steps of `DIV` or `SQRT` in a cycle, and a step more first where their
number is odd, which the parity of the precision decides. That of the
small format is 4 bits, so `SQRT` takes the step more there, and that of
this format 5, odd as the 53 of binary64, so `DIV` takes it here, as in
the FPU: the two runs check both ways of each on every operand. `FMOD`
has the divisor of `DIV`, which is twice its own where `DIV` takes the
step more, so the two runs check both ways of it too.
Each of the three runs fails on a warning of a metavalue as well. The
unit forms its sums and comparisons in every cycle, for the states that
use them, so a register that starts as `'U'` and is read before it is
set warns in the first cycle, or in every cycle of every program on a
core.

`tb_fpu` checks the FPU, `src/fpu.vhd`, with the vectors of the model,
`emulator/test/fpu_vectors.py`, which the emulator replays too. A line is
the state before an access, the access, and the state after it. The test
sets the state over the bus, with CLEAR 1, the values written to X_LO and
X_HI from the deepest, and the flags written to STATUS. It does the
access and compares the word a read returns. After every third command,
the next access comes at once, so that it waits for the command: a read
of X_LO, X_HI, X_S, X_W, STATUS, or REL, which must give what it gives
when read again, or a write of X_LO, X_HI, X_S, or STATUS, which changes
the state after as the test knows. Every 1000th command is reset while
it runs instead. Then it reads STATUS, and X before a DROP for each
value, and compares them with the state after.
There are some 35800 directed lines, for every register, every command,
the depths, the special values, the rounding, the conversions, the
decimal commands, every step of the functions, and the hand-checked
cases of the model's test, and a random sequence of 20000 accesses. Last, it
checks that while a command runs, a read of CMD is acknowledged two
cycles after it is accepted, as any request is that need not wait, and a
read of X waits for the result. Then it resets `DIV`, and `DIV` with
two reads of X waiting, whose ACKs the master gives up. Each reset must
leave no ACK, no value, and no flag, and the command after it must run.
Those resets come as a command starts, and a function runs for thousands
of cycles. So it resets `POW` at 50 distances from its request: each of
the first 32 cycles, six further in, and the last 12 before its end.
After each, `SQRT` and then `HYPOT` must give their results.
As each line stands alone, the lines are dealt out in turn to
`FPU_SHARES` shares, 8, which run in parallel, `run/fpu/1` to
`run/fpu/8`, and each runs those last checks too. A share has its line
numbers, which its reports give. `make run/fpu` runs them all, and
`make run/fpu FPU_SEED=2 FPU_COUNT=200000` a longer sequence.

`test/fpu_slow_vectors.py` adds the slowest `DIGITS`, `SCALE10`, `FMOD`,
and functions that a scan found, with `--scan` the lines of that scan, and
`tb_fpu`'s generic `G_SLOW` reports each command slower than it. Its
lines come after a line `#timed`, and each share has its part of them
after its own: from there on `tb_fpu` times every command, and neither
follows one at once nor resets one. For each
command that the next access does not follow at once, `tb_fpu` counts
the cycles from its request to the ACK of the read of STATUS after it,
which adds some 6, and fails if the most of a command is over its bound:
the times of DEVICES.md §11.5 with a margin, and for `DIGITS` and the
functions 20% above the slowest. It reports
the most of each command that takes more than a few cycles.

`tb_opm` replays the vectors of the sound's model,
`emulator/test/opm_vectors.py`, which the emulator replays too, over the
sound's bus, with `G_CLK_HZ` at 32 MHz, so that a sample is due once in
572 cycles. Each write goes in behind those of the samples just before
its own, so that it is the oldest in the FIFO when its sample starts. The
first 228 writes of a log, which set up the channels, fill the FIFO, and
164 of them wait for its ACK. Each of the 20000 samples, `OPM_COUNT`,
must be the model's. `run/opm/start` starts from a reset, with the seed
`OPM_SEED`, and `run/opm/state` with the envelope's counter at 65521,
the generic `G_ENV_START`, and the model's too, so that the counter
passes its wrap in the 16 bits of the RTL, and its low bits differ from
those of a reset: without the generic, 10923 samples differ.
`run/opm/wrong` replays the vectors of `start` with the last sample
changed, and must fail. It also checks the status after a reset, that
the other words read 0, and that a write of the status with bit 31
clear does nothing, and the rate of the samples: from the first to the
last, each takes 64 · `G_CLK_HZ` / 3579545 cycles, and the sum may be
off by 430 cycles, a little more than the 422 of one sample in the
engine. A log of 500 samples or more has two resets by a program
(DEVICES.md §12.3), each followed by 32 writes of the attack rates and 8
key ons, the first of them in the cycle after the reset, which must go
into the emptied FIFO. `tb_opm` writes the first reset between two
samples, and the second once the engine has computed 100 cycles of the
next sample, which the reset drops. The rate is checked from each
reset to the next, as a reset starts the sample clock anew. `run/opm/high` runs 2000 samples at
268 MHz, the most that `G_CLK_HZ` may be, with a sample every 4792
cycles, where the sums of the sample clock need all 34 bits of its
accumulator. `run/opm/bare` runs 2000 samples of a log whose set-up,
with `--bare`, writes only the attack rates and keys every operator
on, so that the registers it does not write sound as a reset leaves
them. Its 40 writes never fill the FIFO, so the generic `G_WAITS`
false lets none wait.

`tb_pcm` runs the sample player at 1 MHz, so that a cycle is a
microsecond, as a step is in the emulator with `--step-time`, and a
sample at 40000 Hz is due once in exactly 25 cycles. It checks the
status, the rate, and the other words after a reset, the limits of the
rate, that the rate 0 plays nothing, the order of the samples and their
distance, the 0s of an underrun and its flag, a write to the full FIFO
dropped while stopped and held for up to a sample's time while playing,
4096 samples played in order behind it, and a reset. A write of the
status that a read returned, with an odd count, must clear the flag
alone. A reset by a program with the FIFO full and the rate set must
empty the FIFO, set the rate to 0, and play nothing, and a write of
`PCM_DATA` in the cycle after it must go into the empty FIFO and play
first once the rate is set again.

`tb_perf` starts the counters just below a wrap of their low words. It
checks that the cycle counter counts every cycle with `run_i` high and
stands still with it low, that the instruction
counter counts the cycles with `instret_i` high, and that a read of a high
word returns the snapshot of the last read of the low word, across the
wrap. It checks that the event counters count the reads and stores that
the bus accepts but not a stalled one, the skipped steps, and a jump,
the one-word `JMP`, `JMPR`, and `CALL` among them, and a quick
`MOVE R15, c`, but not a quick store of R15, nor a reserved
control word, which halts, and that each has its own
snapshot. It also checks the spare words, that
writes change nothing, and reset.

`tb_tod` runs the clock of the time of day at 2 MHz, so that it counts a
microsecond in every second cycle and each read can be told in advance.
It checks that writes of the seconds only stage them, that a write of
`CLOCK_USEC` sets the clock and "set" and clears the accumulator, that a
read of `CLOCK_USEC` takes the snapshot of the seconds, the end of a
second after 999999, the write of `CLOCK_STATUS`, a value of 1000000 or
more taken as 999999, the wrap of the seconds, the rate over 2020
cycles, and that reset sets everything to 0, the staged seconds too.

`tb_random` runs four generators from the load, reading in every cycle.
It checks that the words of cycles 36 to 39 are the first 16 bytes of
eSTREAM's key stream of Trivium for the key 0 and the IV 0, and the
words of cycles 0 and 2, that the key stream of cycle 1, 32 zeros, reads
as 1, that a pulse of one cycle on the one input bit of a generator, and
on bit 95 of the 96 of another, leaves the words up to the cycle after it and changes every word
from 5 cycles after it on, of 105 checked, that the first word each
pulse changes is the one that a model of the cipher gives, which
holds the bit of the state that an input bit goes to, that STALL is low and each
request is acknowledged in the next cycle, and that a write and a reset
leave the generator, against one that gets neither. A model of the cipher
gave the cycles of the pulse.

`tb_sd_regs` plays the engine and the cards of the SD card controller,
without the held ACK, so that busy shows. It checks the start of each
command and the writes ignored while busy, the bytes of a Read and a
Write, the checks that refuse a command, an engine error and a failed
Init, a card taken out and put in, and the two kinds of reset: one that
abandons a Read, and one that lets a Write on slot 1 run on and report
nothing. And it checks the block of the buffer: `SD_BUFFER`, words read
and written through the block and through the chunks, a Write of what
the block wrote, a block write while busy, and that a request for the
block leaves `SD_CHUNK` and `SD_CSR` whatever its `wb_addr_i`; and that
a unit with the defaults reads 0 at `SD_BUFFER`.

`tb_net_regs` checks the network station's reset values, the counts and
the status that follow their inputs, the writes of the addresses with
`wr_o` after each, the writes that the other words ignore, and reset.

`tb_eth_regs` checks the port for Ethernet frames without the held ACK,
as on a board: no frame taken or sent while not enabled, a frame that
enters the queue only when whole, the window's chunks, the queue in
chunks, filled with 5 frames of 1514 bytes and around the end of the
RAM, with a frame that does not fit dropped and counted, a frame
written during a release, a frame whose chunks are not free, which
writes no word into the frames that wait, a release in the cycle of
`rx_start_i`, which counts for the next frame only, 3000 random steps
of frames and releases against a model of the queue, a disable
during a frame, "no broadcasts", with room and at a full queue, a send
with busy and the buffer on `tx_data_o`, the writes
ignored while busy, and a reset during a send, which lets it finish and
keeps the buffer.

`tb_fetch_stats` drives the events of a few cycles by hand. It checks
that each counter counts its events from the cycle after a write that
clears and starts the counters, up to the write that stops them, that
each cycle counts in the bin of its cause and each flush in the bin of
its cause, that stopped counters keep their values, that a write of 1
starts them again without a clear, the spare words, writes to other
words, and reset.
A second instance, with `G_ENABLE` false, must read 0.

`tb_wb_dmux` sends 5000 random requests through the data bus decoder to
three slaves that stall at random and answer in order at their own pace:
one in the next cycle, one slowly, and one that stalls while it owes an
ACK, as the math unit does. It checks that each ACK reaches the master in
the order of the requests, with the data of the slave and the request it
answers, that a slave gets STB only for a request to it and only while no
other slave owes an ACK, and that a request that may pass is not stalled.

`tb_debug_link` plays a host and a board against the debug link, and
compares every byte that the link sends with a string whose checksum was
worked out by hand: the examples of DEBUG.md §8, the errors `e01` to `e04`,
the dropped packets, the timeout, console bytes both ways with ESC ESC, the
notices `b`, `h`, `o`, `p`, and `x`, the clear, one that a dropped packet started,
a `W` that wraps past `0xFFFFFFFF`, the hold and restart, and the pause: its
notice after and before the answer, the memory and registers while paused,
a hold and a start that keep or begin a pause, a go on, and a halt that
goes first; the bits of the control register above bit 5 at 0, and the 16
words from `0xFFFFFFD0` read at once, with every reserved word among them
at 0 after a write, while the program is paused and while it runs; and the
step: `pause_o` low for exactly one cycle, bit 4 and the
memory during the step, one `p` after it, a quick step, a hold during the
step, a write with bit 5 that does not step, and a step into a halt; and
the breakpoints: their registers and ports, `x` with the lowest number at a
start, a step, and a stop of the core's own, the stop register and how long
it lasts, `p` when no enabled breakpoint is at R15, and a reset that clears
them; the watchpoints: their registers and ports, the entries and the hits
past `G_WATCHES`, the read-only count and address of the hit, `w` with the
lowest number ahead of a breakpoint at a stop of the core's own and after
a step, the stop register and the address of the hit until the go on,
and a reset that clears them; the end of the line's input and its resume: a break, a resume, one
without an end, one with a break in the same cycle, a break after it, and
the bytes taken in the cycles of a resume and of a break; with
`rx_flow_i`, a console byte that waits for room and gets it, one lost with
`o` after `G_WAIT` cycles with a packet behind it, the bytes after that
`o`, a packet with no console byte ahead, and a fall of `rx_flow_i` and a
break during the wait; the registers while the core runs; and the side
client: the memory
while held, reads all the time beside the host's packets, a clear between
two words of a host's `W`, a start, its errors and the registers while
running, a pause and a step that send the host `p`, a go on between two
words of a host's `W` and under its `R`, whose later words are lost or
read 0, and a hold; and the writes of R0 to R15: `e04` while held,
running, and halted, the side client's refusals then, in a step, and on
the way to a pause, R3, R0, and R14 while paused with their read-back, a
read by the side client in the cycle after its write, and one pulse of
`reg_we_o` for each write of R1 to R15.

`tb_link` runs on each core of `CORES`. It is the debug link as a board
uses it: the link is a second master of the data bus, and owns it while
the processor is held, halted, or paused. The test reaches the memory model and the
math unit through `wb_dmux`, loads `test/linkecho.nasm` with a `W`, starts
it, and checks its echo of console bytes, `e02` while it runs, the halt
after a UART break with the registers it left, the restart of DEBUG.md §8,
a pause of the core with its registers, memory, and console, a hold
while it runs, and the single step: R15 after each step of the echo program,
a step into `HALT`, the writes with bit 5 that do not step, and the
breakpoints, 4 on the link and the core: a stop before the echo, a step and
a go on from a breakpoint, and a breakpoint disabled while paused, the
watchpoints, 4 on the link and the core: a stop after the echo's write of
the console, with `w` behind the byte, the stop register, and the address
of the hit, then after a read of the console, and none once disabled, and the
writes of R0 to R15: R3, R0, R14, and R15 at a start paused, a step and a
go on from the written R15, also at an enabled breakpoint, and `e04` while
held, halted, and running, and with `rx_flow_i`, a flood of console bytes
to the echo program with none lost, and a byte that a paused program's
full buffer loses with `o`, with the go on behind it, the halt reason 2
for a reserved control word, the command 31, and for a
`HALT` with bit 0 set, and the
reserved words of the link while the core is held, which read 0 and take
no write. Its input buffer
holds 16 bytes, so that a flood fills it soon. The testbench shows three things a board must
do: each master sees only its own STALL and ACK; the devices are reset at
a start, when `hold_o` falls, and not while the processor is held, so that
the link can reach them; and an instruction ACK that comes after a hold
reset the core is ignored, as Wishbone ignores an ACK while CYC is low.

`tb_trace` runs four times, each against the emulator on the same
program: with the full trace, without the trace, stopped at a step
limit, and with the limit at the step that halts, which ends as a halt
and not at the limit. Its last store to the console reaches the bus
after the report of the halt behind it, so the writer must hold both
lines and the end of the run for the byte. The output and exit status
of each run must match the emulator's exactly.

`tb_core` runs these programs on the core that its generic `G_CORE` names:
`pipeline` by default, or `multicycle`. Both cores have the same ports,
but for the pipelined core's `stats_o`, and the rest of the testbench
serves them both. `make test` runs them on
each core in `CORES`, both by default, and `make test CORES=pipeline` on
one. `make random` and `make programs` run the core in `CORE`, and pass
it on to `test/programs.py` with its option `--core`. `make random-sweep` runs seeds 1 to `RANDOM_LAST`
(1000) of `make random` on each core of `CORES` in turn. The PASS and FAIL lines name the core. The trace, the output,
and the exit status of each must match those of `niceemu -t` on the same
program.

- The three 2004 examples `count`, `replicate`, and `print`, and `wrap`, from
  `assembler/test/`.
- The emulator's probes in `emulator/test/`, `cputest` among them, but
  those that check what only the emulator has: `scrbound`, `screencolor`,
  `screeninvert`, `chunky`, `bitmap`, `hires`, `attrs`, `sprites`, and `font` its
  screen, attributes, sprites, and font, with `--color`
  and `--invert-fg`; `clock`, `clockhost`, `time`, `skip`, `steprate`, and `frames`
  the clock of the time of day, the microsecond counter, `TIME_SKIP`, and
  the frame counter, with `--step-time`, with `--step-rate`, or on the
  host's clock; `keys` and `keyhold` the
  keys held down, the second from the file of `--keys`; `random` the
  words of the emulator's generator, where `tb_random` tests the cores'
  by itself; `sound` and `pcm` the sound and
  its sample player, with `--step-time`, which `tb_opm` and `tb_pcm`
  test by themselves; and `stack` and `trapsym` the
  options `--stack` and `--symbols`. Their memory dumps
  are left out, because the trace lists every memory write. The trace does
  not list data reads, but `reads` counts them with the read counter, so
  its registers show whether the core made each read exactly once and in
  order (ISA.md §8.2). `short` and `shortfar` run the one-word `JMP`,
  `JMPR`, and `CALL` of ISA.md §5.3: skipped, taken forward and back, a
  call and its return, and the farthest target either way. `quick` runs
  the quick instructions of ISA.md §5.4, every command and every shift,
  with the ends of the constants. It is the one probe assembled with the
  quick instructions: the others, and the programs of `test/`, count a
  word for each constant, so the Makefile assembles them with `niceasm
  --long`, and one assembled by hand without it has other addresses.
  `mpu`, `mpu64`, and `mpubits` read every word of the math unit.
  `fpu`, `fpustack`, `fpudec`, and `fpufunc` use the FPU: the views, a
  few commands of each group, the stack and its faults, the decimal
  commands, and the functions.
  `fpu` reads the time, so its counters are memory in both.
  `fpudec` runs again with random pauses, with pauses held for up to
  3000 cycles, and one step at a time, so that pauses and steps come
  while the core waits for `DIGITS` and `SCALE10` (DEVICES.md §11.5).
  `perf` reads the instruction counter, and
  checks the cycle counter only through flags, because the emulator counts
  steps, not cycles.
- `test/shift.nasm`.
- `test/addwave.nasm`, the worked example of ISA.md §11 between plain
  instructions. Its values are those of the timing diagram
  [doc/flow.png](../doc/flow.png).
- `test/instret.nasm`, also on a memory that stalls in 30% of the cycles.
  It reads the instruction counter right after a store to RAM, which the
  data bus decoder makes the read wait for, after a read of RAM, as the
  source of a store, and twice in one instruction.
- `test/todbus.nasm` sets and reads the clock of the time of day through
  `tb_core`'s bus decoder, and reads `READ_LO`, the word after it, which
  stays the performance counters'. It reads only what the emulator, on the
  host's clock, and the core, on its cycles, have in common, so its trace
  is compared as the others are. It runs again on a memory that stalls in
  30% of the cycles.
- `test/randombus.nasm` reads and writes the word of random numbers
  through `tb_core`'s bus decoder, and reads the words before and after
  it, which stay the performance counters'. The emulator's words differ
  from the core's, so each is the count of a shift of 1 to the right,
  which leaves 0 for a word of the generator, as it is never 0, and 1
  for the 0 that the performance counters read there. So the run fails
  when the decoder does not select the generator. It runs again on a
  memory that stalls in 30% of the cycles, and with `G_CYCLE_COUNTER`
  false, where the word is memory, which the shifts tell too.
- The hazard programs of MICROARCH.md §9, step 4, each also on a memory
  that stalls in 30% of the cycles. `test/hazard.nasm` makes each hazard
  of MICROARCH.md §5 with no padding: flags tested by the next
  instruction, conditional reads and stores right after the write of SR,
  registers read by the next instruction, R14 and R15 as pointers, stores
  into the next few words, and jumps over `HALT`. It checks its own
  results, and a failed check ends at a reserved word, with R12 naming the
  section. So the emulator's run must end with R12 = 0 and exit status 0,
  which also shows that no jump fell into a `HALT`. `test/sidefx_prog.py`
  writes a program with every mode in every field of one `SUB`, all on R2
  or R14, which holds every pair of side effects on one register, and
  every pair of a `SUB` that writes the register and a `SUB` that uses it
  next, or one instruction later. It does not check itself.
  `test/pcfx_prog.py` does the same for R15, whose side effects are
  jumps, in one instruction only. Each instruction sits in a block of its
  own, with words around it that lead to the next block, and the script
  models each instruction to choose its operation, constants, and address
  so that it gets there. It checks itself: R12 is 0 at the end only if
  every block ran once.
  `test/smc_prog.py` writes a program that stores a NOP over a `HALT` 1
  to 40 words ahead, from the next word to beyond FETCH's buffer and its
  requests in flight, so that some store lands in the pair whose fetch
  the bus accepts in the same cycle (MICROARCH.md §5.5): three of its
  forty stores do with no stalls, and two with 30%. It checks itself:
  R12 is 0 at the end only if every `HALT` was passed. The programs
  `test/latecount.nasm` to `test/shiftjump.nasm`, listed in test/README.md, test
  the operand rules of MICROARCH.md §7.4: the shift counts WRITE reduces
  in a cycle of its own, the destinations adjusted by one, R14 and R15 in
  every field, R0, stores into fetched code from late instructions, the
  read counter and the instruction counter around them, jumps into
  constant words, and every shift into R15, `0<0` among them, whose
  opcode is `MOVE`'s. `test/samereg_prog.py` writes one more, with one
  register in all three fields of a shift, for every pair of source
  modes and six destination modes. None of them checks itself; the
  core's trace is compared with the emulator's. So the emulator's run of
  each program from `latecount.nasm` on must get to its end, which its
  exit status shows: 0 for a `HALT`, or 2 for `jumpwords.nasm`, which
  ends on a reserved word. `smclate.nasm` jumps to a reserved word when
  a store into its code goes wrong, so it fails then.
- `cputest`, `reads`, `mpu`, `mpu64`, `mpubits`, `fpu`, `perf`, `events`, `sd`, `bytewin`, and `eth` again, on a memory that
  stalls in 30% of the cycles.
  `sd` runs with an image in slot 0 that `make test` makes in the run's
  directory, and the emulator with a copy of it, which it writes.
- The runs with a pause, which must not change the trace (the generics
  of `tb_core` below): `cputest` with random pauses on a memory that
  stalls, as `cputest_pause`; `cputest`, `sd`, `eth`, and `breaks` with
  pauses held for a random time, as `cputest_hold` and so on; and
  `cputest` and `reads` one step at a time, as `cputest_step` and
  `reads_step`, the second on a memory that stalls. The first 30 random
  programs run again with random pauses and with held ones, as
  `random_pause_N` and `random_hold_N`.
- On the pipelined core only, `test/fstats.nasm`, also on a memory that
  stalls in 30% of the cycles. It reads the fetch statistics around a
  loop of jumps, and checks what any run must give: the causes add up to
  the cycles, at least the loop's micro-operations retired, at least one
  jump and one flush for a jump per round and no flush for another cause,
  and cycles of refill after both kinds of jump. Then a store into the
  next word must flush once, for a store into fetched code. The
  emulator has no fetch statistics, so the run is not compared with it:
  it must end with R12 = 0 and exit status 0. `test/bubble.nasm` runs
  the same way: it reads the cycle counter before and after each kind of
  jump, and checks the bubbles below. `test/readwait.nasm` is compared
  with the emulator, and `tb_core`'s line of read waits (The pipelined
  core) must give 1 and 1 that went on, and 0 and 2 dropped: its reads
  behind a skipped jump and behind a skipped control word must not wait.
- On both cores, `test/mapfetch.nasm`, also on a memory that stalls in
  30% of the cycles, with `tb_core`'s `G_MAP`: the map register of
  `sim/wb_mem.vhd`, which shows RAM or a ROM at `0x1000`–`0x10FF`. It
  writes the register, and at once calls into the words it changed,
  jumps there with `MOVE R15, label`, reads one, and runs straight on
  into them, and checks that each ran the new words. The store's
  address comes from a register written long before, from one that the
  instruction before wrote, and from SR, the three that WRITE compares
  with the register (MICROARCH.md §5.5). The emulator has no map
  register, so it must end with R12 = 0 and exit status 0.
- 100 random programs from `test/random_prog.py`, each stopped at 300 steps,
  on a memory that stalls in 30% of the cycles. Besides random ALU and
  shift instructions, they use R15 with every side effect, the one-word
  `JMP`, `JMPR`, and `CALL`, `HALT`, the reserved control words, and the
  read counter. A fifth of the ordinary instructions are quick ones
  (ISA.md §5.4), and so are some of the jumps. Most jumps skip only a
  few instructions, and sources often read a register that one of the
  last three instructions wrote. A program mostly ends in a loop that a
  jump back closes, after a third of its instructions on average,
  and more steps add little: so the runs are many and short, and the 100
  run 11495 different instructions in 29768 steps. A random program may read any address, and now and then one reaches the cycle counter at
  `0xFFFFFF40`, where the core counts cycles and the emulator counts steps
  (DEVICES.md §3). The microsecond counter at `0xFFFFFF44`, the clock of
  the time of day at `0xFFFFFF46`–`0xFFFFFF49`, and the random numbers at
  `0xFFFFFF52` differ likewise. So these
  runs make the words of the counters, the clock, and `RANDOM` ordinary memory on both
  sides, with the generic `G_CYCLE_COUNTER` and the emulator's
  `--no-cycle-counter`, which makes the emulator's frame counter at
  `0xFFFFFF10` (DEVICES.md §1.11) memory too, as the core's memory model
  has none. The emulator's font RAM and character ROM, at
  `0xFFFE0000`–`0xFFFE3FFF` (DEVICES.md §1.8), are not in the core's
  memory model, so the emulator makes them ordinary memory with
  `--no-font`, and neither are the screen's mode word at `0xFFFFFF87`
  (DEVICES.md §1.10), the palette at `0xFFFD2000`–`0xFFFD20FF`
  (§1.12), and the sprites' words (§13), which `--no-screen-mode` makes
  memory. The floating-point unit's eight words,
  `0xFFFFFF88`–`0xFFFFFF8F` (DEVICES.md §11), are memory on both sides,
  with the generic `G_FPU` false and `--no-fpu`, which leaves the FPU to
  its own tests. `tb_core` has no sound, so its eight words,
  `0xFFFFFF08`–`0xFFFFFF0F` (DEVICES.md §12), are memory there, and
  `--no-sound` makes them memory in the emulator. Nor has it the keys
  held down at `0xFFFC0000`–`0xFFFC0008` (DEVICES.md §14), which
  `--no-keys` makes memory. The generic `G_FETCH_STATS` false makes the
  fetch statistics read 0 and ignore writes, as in the emulator. The
  instruction counter and the math unit stay, because both sides agree
  on them.

`test/random_stats.py` shows how well the random programs test the core
(MICROARCH.md §9, step 8). It runs a range of seeds on the emulator, as
`make test` does, and reports where the steps run, how much of each
program runs, how the runs end, and
how often they make the hazards of MICROARCH.md §5, beside the benchmark's
shares, which it reads from the table of MICROARCH.md §5.6. With `--generator`, it measures another version of
`random_prog.py`.

`make programs` runs the test programs of the runtime and of the
translator, and 10 random modules of `translator/test/fuzz.py` in each of
six of its modes, `--inline-fpu` among them (`FUZZ_PROGRAMS`), on the core (MICROARCH.md §9, step 7). It is not part of
`make test`, because it takes minutes: it makes 939 programs and runs
662 of them, the others being the same as one of those, with some 9.3
million steps on the emulator. In nvc, `SIM=nvc`, it took 7 minutes on
the pipelined core on 20 CPUs on 2026-11-14 (#169), bound by
`libc_mchess`, and GHDL, at some 3300 steps a second, takes several
times as long. CI runs it in nvc on both cores, a job for each, of 15
minutes on the pipelined core and 24 on the multi-cycle one on
2026-11-23. `SHARD=I/N` runs the Ith of N shares of the
programs, of nearly equal steps, longest first. That run is the release's: the
top-level `make slow` leaves `make programs` out ([RELEASE.md](../release/RELEASE.md)).
`make programs` does not run `runtime/libc/test/fuzz_printf.py`,
`fuzz_strtod.py`, or `fuzz_math.py`, which need clang and run on the
emulator in the top-level `make slow`, or the benchmark, which `make
core` in `bench/` runs. `make test KEEP=DIR`
in `runtime/` and `test/run.py --keep DIR` and `test/fuzz.py --keep DIR` in `translator/` run their
tests and leave the programs in `build/programs`, with the console input
of those that read one. `test/run.py --keep` keeps a case translated
with a smaller memory when that gives the same result, so that
`___wasm_start` clears less of it ([translator/README.md](../translator/README.md)),
and so do the runtime's tests that are translated from wasm
([runtime/README.md](../runtime/README.md)).
The programs that use floats use the FPU,
`src/fpu.vhd`, as on the emulator. Then `test/programs.py` runs each on the core and
on the emulator and compares them, as `make test` does, with the console
input on both sides. A program that is the same as another, `.bin` and
`.input`, runs once: many translator cases come out the same in their
three modes. The runtime's clock reads the cycle counter, so these
runs make its two words memory, as the random programs do, and they make
the emulator's keys held down and their signature (DEVICES.md §14)
memory with `--no-keys`, as `tb_core` has no keyboard.

`test/programs.py` runs a `.bin` on a core in the simulator and compares its output
with the emulator's. `--sim` picks GHDL or nvc. `--stall PERCENT` sets `G_STALL` of the memory, and
`--core` picks the core (`make programs`). A run also fails if the
simulator writes more than 256 MB of messages, as a warning in every
cycle does: the messages go to a file, the simulator is stopped once
they pass the limit, and the failure shows their size and their start.
The pipelined core's longest program writes some 90 MB of warnings of
metavalues on the bus.

`make random` runs more random programs, with the seeds, step count, and
stall rate given as variables:

    make random RANDOM_SEEDS="$(seq 101 200)" RANDOM_STALL=60 RANDOM_STEPS=1000

When a run fails, `test/trace_reads.py` helps to see why. It takes the
program and the two traces, replays the emulator's trace to the first
line that differs, and prints the data reads of that instruction, with
the names of the I/O words it knows:

    test/trace_reads.py build/random_65.bin build/run/pipeline/random_65/core.expected \
      build/run/pipeline/random_65/core.out

**The generics of `tb_core`.** The generic `G_CYCLE_COUNTER` set to false sends
nine words to the memory model instead of their devices: `CYCLE_LO` and
`CYCLE_HI` at `0xFFFFFF40` and `0xFFFFFF41`, `TIME_LO` and `TIME_HI` at
`0xFFFFFF44` and `0xFFFFFF45`, the clock of the time of day at
`0xFFFFFF46`–`0xFFFFFF49`, and `RANDOM` at `0xFFFFFF52`, as
`--no-cycle-counter` does in the emulator. The generic `G_FPU` set to false sends the
FPU's eight words to the memory model, as `--no-fpu` does. The generic
`G_MAP` gives the memory model its map register at `0xFFFFFF02`, which
the emulator does not have, and sets the core's `G_MAP_BASE` and
`G_MAP_MASK` to it, for `test/mapfetch.nasm`.

With the generic `G_PAUSE` = P, `tb_core` raises `pause_i` in a random
P percent of the cycles. With `G_PAUSE_HOLD` = H as well, a pause starts
in P percent of the cycles and is held until the core has paused, then
for a random 0 to H - 1 cycles more. With `G_SINGLE_STEP`, it holds `pause_i` at 1
from reset on, lowers it for one cycle each time the core has paused,
and checks that each such pulse runs exactly one step. None of them may
change the trace. With `G_PATCH_STEP` = S as well, `tb_core` writes
`G_PATCH_DATA`, a word in hex, to `G_PATCH_ADDR` through the data bus
while the core is paused after S steps, and hides the write's ACK from
the core. `make test` runs `test/pausepatch.nasm` so, and compares its
trace with the hand-checked `test/pausepatch.expected`, since the
emulator sees no such write. `tb_core` also checks that no bus cycle is
open while `paused_o` or `halted_o` is 1, that the two are never 1 at
once, that `regs_o` does not change while the core is paused, and that
`halt_reason_o` is the reason of the halting step. It also drives `run_i` of the
counters with `not paused_o and not halted_o`, and checks that the cycle counter
counts exactly the cycles after reset in which that is 1.

The generic `G_BREAK_AT` lists the addresses of breakpoints in hex,
between blanks, at most 8. `tb_core` gives the core them all enabled, and
goes on from each stop at one, with `pause_i` 1 for a cycle. With
`G_BREAK_LOG`, it writes `stop` and R0 to R15 in hex to that file at each
stop. `test/break_stops.py` writes the same list for the emulator, from
the `x` notices of its debug link, and `make test` compares the two for
`test/breaks.nasm`. It also checks the number of stops against
`STOPS_breaks` of the Makefile, counted by hand in the program, as a
breakpoint that the program never reaches stops neither side. A stop is
not a step, so the trace stays the emulator's.

The generic `G_WATCH_AT` lists watchpoints, at most 4, each an address in
hex and its kinds, `r`, `w`, or `rw`, such as `1Crw FFFFFF20w`. `tb_core`
gives the core them all enabled, and goes on from each stop after a hit
as from a breakpoint. Its log line adds `w`, the lowest number that hit,
and the address of the hit, and `test/break_stops.py --watch` writes the
same from the `w` notices. `make test` compares the two, and their number
with `STOPS_watches`, for
`test/watches.nasm`, `watches`, and on a stalling memory,
`watches_stall`: reads and writes in each addressing mode, two reads in
one step, a skipped read, a read that must not pass a hit before it, a
read and a write of a word whose writes alone are watched, the write
right after a store that hits nothing, an I/O store, and a jump through
memory. Each of the four watchpoints hits.
`test/storewatch.nasm`, `storewatch_stall`, hits a watchpoint with the
second of two stores in a row, on a memory that stalls so often that
the second store finds DBUS's register full and waits for room. The
core must stop after it has happened, as the emulator does.

With the generic `G_RETIRE_LOG`, `tb_core` writes a retire log: a line
for each step the core reports, with the cycle it is reported in,
counting from the first cycle after reset, and the address of the
instruction in hex. A third field has a letter for each cycle since the
line before: its cause from `stats_o` (MICROARCH.md §8.1), `a` for cause
0 to `n` for cause 13, followed by `A` to `D` for the cause of a flush in
that cycle. The letters lag the cycles by two, as `stats_o` does, and
the multi-cycle core reports `n`, OTHER, in every cycle. `make -C bench
core` writes it, `bench/pipecycles.py --retires` compares it with
the cycle model, step by step, and `--causes` by cause, phase by phase ([bench/README.md](../bench/README.md#the-cycle-estimate)).

## The formal checks

`make formal` runs the SymbiYosys jobs in `formal/`. It is not part of
`make test`, because it needs more tools: Yosys with the GHDL plugin,
SymbiYosys, and the solvers Yices 2 and Boolector. CI installs the OSS
CAD Suite of 2026-09-30, which has them all: Yosys 0.69, GHDL 7.0.0-dev
with its plugin, Yices 2.7.0, and Boolector 3.2.4. It is also tested with
Yosys 0.56 and GHDL 6.0. GHDL 4.1, which CI used before, cannot
synthesize `shift_right` or `shift_left` of `numeric_std_unsigned` by an
amount that is not constant, so the formal code uses `srl` and `sll`
instead.

A job is a `.sby` file in `formal/` for one unit, with a wrapper that
connects the unit to the checkers of its ports. A job has tasks: `prove`
proves the assertions for every cycle, by k-induction of the depth the
job gives or by PDR; `bmc` checks them for a bounded number of cycles
after reset; and `cover` shows that the unit can reach what the
properties talk about. The assertions and the invariants that an
induction needs are in the unit's source under its generic `G_FORMAL`,
which the jobs set and every other use leaves false. `make
formal/UNIT/TASK` runs one task, for example `make formal/pipe_fetch/prove`.

| Job | What it proves | `prove` or `bmc` | Takes |
|---|---|---|---|
| `multicycle` | The ports of the multi-cycle core, and the rules of a stopped core (`core_check`). | k-induction of depth 2, Yices | 10 seconds |
| `nice_pkg` | The shift, the ALU, the flags, the block compares, and the long form of each quick instruction, which both cores share, for every input. | depth 1, Boolector | half a minute |
| `pipe_fetch` | FETCH: DECODE sees the words of the addresses FETCH names, within the range the core relies on. | k-induction, Boolector | about a minute |
| `pipe_decode` | DECODE: what PREPARE's proof assumes of it, and its redirects of FETCH. | k-induction, Yices | 15 seconds |
| `pipe_prepare` | PREPARE: its data reads go out only when the core is certain to run the instruction. | k-induction, Yices | seconds |
| `pipe_dbus` | DBUS: read data in the order of the ACKs, none lost. | k-induction, Yices | seconds |
| `pipe_write` | WRITE: a halt stays, a paused WRITE does nothing, a step comes after a pause, the breakpoints and the watchpoints, a register write, and PREPARE's assumptions about WRITE. | k-induction, Yices | seconds |
| `pipeline` | The ports of the pipelined core and its own assertions, for 12 cycles after reset, and for 12 from a core paused at reset. | `bmc` and `bmc_paused` of 12 cycles, ABC | 3 minutes, and 5 beside the other jobs; 1.5 for `bmc_paused` |
| `wb_dmux` | The data bus decoder: the ACKs come back in order, from one slave at a time. | PDR | seconds |
| `tod` | The clock of the time of day: its bus port, and the microseconds below 1000000. | k-induction of depth 10, Yices | seconds |
| `random` | The word of random numbers: its bus port, and a read that never returns 0. | k-induction of depth 4, Yices | seconds |
| `sd_regs` | The SD card controller's bus and engine ports, with and without the held ACK. | k-induction of depth 10, Yices | seconds |
| `net_regs` | The network station's bus port, and what sets its addresses and `wr_o`. | k-induction of depth 10, Yices | seconds |
| `eth_regs` | The port for Ethernet frames: its bus and station ports, with and without the held ACK. | k-induction of depth 10, Yices | seconds |
| `perf` | The performance counters, against a model. | PDR | a minute |
| `fetch_stats` | The fetch statistics: what each cycle does to the counters. | k-induction, Boolector | a few seconds |
| `fpu` | The FPU's port for every command, and its stack against a model of DEVICES.md §11.4 for the commands of the stack. | k-induction, Boolector | seconds, and about 12 minutes for `prove_stack` |
| `mpu` | The math unit's port, its waits, its quotients and remainders for every pair of operands, its bit counts, and its square root. | k-induction, Boolector | about 2 minutes |
| `debug_link` | The debug link's ports and the guarantees of its header, with and without a ROM. | k-induction of depth 4, Yices | seconds |
| `opm` | The sound's port and FIFO: each request gets one ACK, and a held write ends at the next sample. | k-induction of depth 4, Yices | seconds |
| `pcm` | The sample player's port and FIFO, as for the sound. | k-induction of depth 4, Yices | seconds |

Each job also has a `cover` task, with Yices, or Boolector for
`nice_pkg`, `debug_link` a `cover_side` for its side client, and
`eth_regs` a `cover_nohold` for the port without the held ACK. The
times are those of one `make formal` with Yosys 0.56, all jobs at once
on 20 CPUs. The paragraphs below say what each job assumes and asserts.

The FPU's arithmetic unit has no job, as `formal_fpu` puts a free
stand-in in its place, below.

`formal_multicycle` connects the multi-cycle core to `core_check`, which
both cores share, and which puts a checker on each of its two buses.
Every input is free, apart from a reset in the first cycle, so the solver
plays every slave and every program. Each checker
assumes the rules of the other side of its port and asserts the core's:

- The instruction bus and the data bus (`wb_master_check`), as pipelined
  Wishbone B4 masters. Generics set the widths of the address and the data,
  so one checker serves both buses. The checker assumes that a slave sends
  ACK only while CYC is high and only for an accepted request. It asserts
  that STB is high only with CYC, that a stalled request is held with WE,
  ADDR, and DATA unchanged, that CYC stays high while a request waits for
  its ACK, from the cycle after it is accepted on, that at most one
  request waits at a time, and that reset drops CYC and STB. A slave with
  a registered ACK relies on CYC in that first cycle, so dropping CYC then
  would be no clean way to abandon a request.

`core_check` also asserts the rules of a stopped core
(MICROARCH.md §6.1), with `pause_i` free, so that the system around the
core may take the buses over: a halted core has no bus cycle open and
stays halted until reset, with `halt_reason_o` other than `HALT_NONE`
exactly then; a core that is paused, with `pause_i` still 1, stays paused
with no bus cycle open and `regs_o` unchanged; it is never paused and
halted at once; and once `paused_o` falls, it reports a step on
`retire_o` before `paused_o` rises again. With two
breakpoints and two watchpoints, whose addresses and enable bits are
free, it asserts that the core pauses without `pause_i` only when R15 was
an enabled breakpoint or `wch_hit_o` has a bit set, and then stays paused
until `pause_i` has been 1, that a pause with a bit of `wch_hit_o` set
comes right after the step that hit, as the last step reported is at
`wch_pc_o`, and that `wch_hit_o` holds while the core is paused and is 0
once it goes on.

`formal_wb_dmux` checks the data bus decoder with three slaves and up to
three ACKs owed. Every input is free. It assumes that the master raises
STB only with CYC, and that a slave sends ACK only while CYC is high and
it owes one. It asserts that a slave gets STB only with the master's STB
and only when the select names it, that no slave gets STB while another
owes an ACK, that the master's request is accepted exactly when a slave
accepts it, and that the master's ACK and data are those of the slave
that owes ACKs, only while the master is owed one. So all the requests in
flight are at one slave, and the ACKs come back in order. Its `prove`
task uses PDR (`abc pdr`), which finds the invariants that tie the
decoder's count to the checker's, so the decoder needs no `G_FORMAL`.
The `cover` task shows a request that waits for another slave's ACKs,
the most ACKs owed, and a switch from one slave to another.

The `prove` task proves the assertions for every cycle by k-induction of
depth 2, in a few seconds. The induction needs invariants that tie the ports to the core's state: the state
is one of its 13 values, and each bus has CYC high exactly in its wait
states. The core asserts them itself when its generic `G_FORMAL` is true;
`formal_multicycle` sets it, and the other users leave it false. The
`cover` task shows that the core can do what the properties talk about:
a step, a store, a halt, a pause, a step after a pause, a stop at a
breakpoint, going on after one, a stop at a watchpoint, and a step after
a register write.

`formal_tod` checks the clock of the time of day with every input free,
at a `G_CLK_HZ` of 1 MHz, so that it counts in every cycle. It asserts,
with `wb_slave_check`, that the bus port acknowledges each request in the
next cycle and never stalls, that a read of `CLOCK_USEC` returns at most
999999, and that a read of `CLOCK_STATUS` returns 0 or 1. `tod.vhd`
asserts itself that the microseconds stay below 1000000, without which the
induction starts from states that reset never leads to. The `cover` task
shows a second that ends and the clock set.

`formal_random` checks the word of random numbers with every input free,
three bits of input among them. It asserts, with `wb_slave_check`, that
the bus port acknowledges each request in the next cycle and never
stalls, and that the ACK of a read never carries 0. k-induction starts
from any state of the generator, so the proof holds for every state that
an input leads to. The `cover` task reads the 1 of cycle 1 and another
word.

`formal_sd_regs` checks the SD card controller's registers with every
input free, and an engine that answers only while a command runs. It
asserts that no command starts while one runs, that a command's slot and
sector hold until it ends, and that `busy_o` follows it. With the held
ACK, it asserts what `formal_mpu` asserts of a port that may wait; the
task `prove_nohold`, without it, adds `wb_slave_check`. A request may be
for the block of the buffer, with any `wb_addr_i`: it asserts that such a
request is acknowledged in the next cycle and starts no command. The
`cover` task shows a held command that ends with its ACK, a Write that
runs on through a reset, a Read that reset abandons, and a write of the
block.

`formal_net_regs` checks the network station's registers with every
input free. It asserts that a write of an address sets it, with `wr_o`
in the next cycle, that the addresses change at no other time but reset,
and their reset values. The `cover` task shows a write of each address.

`formal_eth_regs` checks the port for Ethernet frames with every input
free, and a station that ends a send only while one runs. It asserts that
`busy_o` follows a send, that no send starts while one runs, that its
length is 14 to 1514 and holds, and what sets and clears "enabled". With
the held ACK, it asserts what `formal_sd_regs` does of a port that may
wait, and `eth_regs`'s `G_FORMAL` proves the invariants of its two held
ACKs and of the queue: at most 256 chunks are used, the tail is the
head plus the chunks used, and a word of the station lands only in a
chunk that no frame waiting holds; `prove_nohold` adds `wb_slave_check`. The `cover`
task shows a held send and a held enable that end with their ACK, and
`cover_nohold` a send that runs on through a reset.

`formal_nice_pkg` proves the functions that both cores share, for every
input. They are combinational, so a bounded check of depth 1 covers every
value, and the job needs no induction step.
The shift of ISA.md §5.2, written as the loop that repeats n times and run
for counts up to 66, gives what `shift` gives. Beyond that, `shift` gives
for n what it gives for a smaller count that the loop would give the same
for: 33 for a fixed fill, n − 32 for a 32-bit rotation, and n − 33 for a
rotation through C, which checks the digit sum of `mod33`. So the shifter
follows §5.2 for every count. `shift_fast` of `shift_prep`, the pipelined
core's shifter, gives what `shift` gives, also when WRITE prepares the
count in two steps, as it does for a count it must reduce itself. The ALU
with its one adder gives what the operations of ISA.md §5.1 give, written
out one by one with the carry and overflow rules of that section, and
`flags` sets the five flags of §6 and nothing else. The quick
instructions become those of the table of §5.4, written out by command,
and no other word is quick. The block compares of
MICROARCH.md §5.5 cover their ranges: a word within 16 of FETCH's oldest
word lies in one of the three blocks that WRITE tests, given that the
oldest word moves by at most four words a cycle, which `formal_pipe_fetch`
proves, and a word within 4 of an instruction's address lies in its block
or the next. `tb_shift` checks a sample of the same by simulation. The
table of `mod33` is mapped to logic in the job, which the solver takes in
half the time that it takes the ROM. Boolector proves it in under a
minute; Yices does not finish.

`formal_pipe_fetch` proves FETCH of the pipelined core for
every cycle. Every input is free: every slave, every redirect, and every
DECODE that takes no more words than it is offered. The properties are in
`src/pipe_fetch.vhd` under `G_FORMAL`, because their invariants name its
registers. Memory holds a free but constant value at a free but constant
address (`anyconst`), and any value elsewhere, in every ACK. The
assertions say that whenever DECODE sees that address, it sees that value:
the words come from the addresses that `addr_o` names, also after a
redirect, a redirect to an odd address, and a redirect with requests in
flight, whose words must be dropped. They also say that the words lie in
the range that FETCH's end register closes, which bounds the words the core compares with each store,
and they check the bus port as `wb_master_check` does, but on the
counter of requests in flight. `stop_i` is the halt of `pipeline.vhd`,
and after a cycle of it FETCH makes no new request: a request stays on
the bus only while it is stalled. So a halted pipelined core fetches
nothing from its second cycle on, if the bus does not stall. The range
is at most 16 words, and the oldest word moves by at most four words a
cycle, so its block is the one before `blk_o` or `blk_o` itself, which is
what WRITE's compare with the fetched words relies on (MICROARCH.md
§5.5). The invariants tie that counter, the
requests to drop, the next pair to request, the buffer, and that register to
each other, which makes the assertions inductive in two steps. Boolector
proves them in about a minute; Yices does not finish. Breaking the drop
of stale words, or of an odd address's low word, fails the proof.

`formal_pipe_decode` proves DECODE for every cycle. Every input is free:
the words from FETCH and their count, at most four, PREPARE's ready, and
WRITE's flush. The properties are in `src/pipe_decode.vhd` under
`G_FORMAL`. The assertions are what the proof of PREPARE assumes of
DECODE: a micro-operation is emitted only when PREPARE takes it and no
flush comes; the micro-operations of an instruction come in order, the
first marked first and the last marked last, each with the same
instruction; the instructions emitted since the last flush have
consecutive ids; and the fields of each micro-operation agree with its
instruction word, `next_pc` and the block among them. They also say that
DECODE takes no more words than FETCH offers, and a whole instruction or
nothing, with its constant words in the order dest, s0, s1 (ISA.md
§2.3), and that it redirects FETCH only as it takes a jump or a call of
one word, `MOVE R15, c`, or `ADD R15, R15, c`, to the target that ISA.md
§4.3 and §5.3 give. The invariants
tie `dec_r`, `dec_q`, and the id counter to the last micro-operation
split off, and `skid_r` to it and to the last one emitted. PREPARE's proof assumes that a new instruction's id differs
from the last one emitted, also across a flush, where DECODE proves
consecutive ids only since the flush; `p_check` in the whole core asserts
what PREPARE relies on, that a new instruction in PREPARE never has the
id of the one in WRITE, which holds because a flush empties WRITE.

`formal_pipe_prepare` proves PREPARE for every cycle. Its inputs are
free, within assumptions that model DECODE and WRITE as far as PREPARE
relies on them: DECODE emits the micro-operations of each instruction in
order, with the fields it decodes agreeing with the instruction word
(`decoded_ok` in `src/pipe_pkg.vhd`, which `pipeline` also asserts in
simulation), WRITE holds what PREPARE moves on while it runs, SR and
WRITE's condition of the instruction change only while WRITE holds a
micro-operation that may change them, and WRITE does not flush while
PREPARE holds an instruction that has made a data read. The assertions
say that the read request is held while the bus stalls it, that it never
goes out with `C_MAX_OUT` requests in flight, that a micro-operation makes
all its reads and no more before it moves on unless its condition is
false, that PREPARE never finds the condition false of an instruction
that has made a data read (MICROARCH.md §5.3), and that a read is on the
bus only while the core runs, so that a halted core makes no data read,
and that what PREPARE moves on agrees with its instruction word, which
the proof of WRITE assumes. PREPARE counts a store that
WRITE puts on the bus in the cycle of a read, so that no more than
`C_MAX_OUT` requests are in flight.

`formal_pipe_dbus` proves DBUS for every cycle, with a `wb_master_check`
on its bus port. Requests and read data are numbered in the order the bus
takes them. The solver picks one request and one read datum, of free but
constant numbers, and the datum has a free but constant value. The
assertions say that the request's ACK is taken for a read exactly when it
was one, and that WRITE finds the datum's value wherever DBUS shows that
datum, so the read data come in the order of their ACKs, none lost.  DBUS
drives 0 as the write data of a read, so that it does not change on the
bus while the read is stalled. It also proves PREPARE's assumptions about
DBUS: the count of requests in flight stays in its range, and grows by at
most the one request the bus accepts, and the bus accepts the store that
waits in `st_r` exactly when fewer than `C_MAX_OUT` are in flight and the
bus does not stall. And one waits there only if WRITE queued it the cycle
before, or it waited then and the bus did not accept it.

`formal_pipe_write` proves for every cycle, with every input free, that a
halted WRITE stays halted until reset, and that neither a halted nor a
paused WRITE makes a store or accepts a micro-operation. It also proves
that once WRITE leaves `PAUSED_ST`, it reports a step before it pauses
again, whether or not `paused_o` had risen: it does not pause while
`after_go` is 1, and only a report clears it. And it pauses without
`pause_i` only on the breakpoint flag of the next instruction, in its own
micro-operation or, while it holds none, in PREPARE's, or after a hit of
a watchpoint, and then stays paused until `pause_i` has been 1. The hits
hold while it is paused, and going on clears them. A register write taken in
`PAUSED_ST` with `pause_i` at 1 is in the registers the next cycle, with
ISA.md §4.3 applied, and nothing else changes them while paused.

`formal_pipe_write` also proves PREPARE's assumptions about WRITE, with
the model registers of PREPARE's proof: it holds the
micro-operation PREPARE moved on until it retires it or flushes; SR
changes only while WRITE holds a micro-operation that may change it, or
with a flush or a reset, or in `PAUSED_ST`, where a register write may
set R14; WRITE's condition likewise, while it holds an instruction's
first micro-operation, or else to the condition PREPARE found for the
one it holds; and WRITE leaves `RUN_ST` only with a flush or a reset.
Two more need no model: WRITE takes no micro-operation in a cycle it
flushes, and it queues a store only from a valid micro-operation that
stores, while PREPARE has no read on the bus.
These are weaker than what PREPARE's proof assumed before: a
micro-operation of two cycles changes SR and the condition in its first,
and WRITE clears only the valid bit of a micro-operation it drops. The
proof of PREPARE holds with them, with one more invariant.
Its only assumption about PREPARE, that the micro-operation agrees with
its instruction word, is what PREPARE's proof asserts as `f_out_decoded`.

So every assumption of a stage proof is proven of the stage it names, or
checked in the whole core by `p_check` in `src/pipeline.vhd`, on every
simulation and in `formal_pipeline`. DECODE's proof discharges PREPARE's
assumptions about DECODE, and the proofs of WRITE and DBUS those about
them, all that need PREPARE's model registers among them. One,
`f_st_queue`, that a store waits in DBUS only if one could have come,
follows from a property of each of the two proofs, `f_st_src`. `p_check`
asserts the two that lie between the stages, `f_keep` and `f_keep_read`:
no flush comes after a data read of the instruction in PREPARE, nor
while one waits to be issued.

`formal_pipeline` puts `core_check` on the pipelined core, with 8 requests
waiting at most on the instruction bus and 4 on the data bus. The core's
own assertions hold there too: those of `pipe_fetch`, and those of its
process `p_check`, among them the data access rule of MICROARCH.md §9,
that no flush leaves read data owed. The properties of DECODE and PREPARE
stay out of it: each is proven for every cycle with free inputs, which
covers everything the whole core can do, so their shadow registers would
add only time to the bounded check, a sixth with DECODE's in a trial. It
also asserts,
through `core_check`, what it asserts of the multi-cycle core about a
halted and a paused core, with `pause_i` free, and about two breakpoints.
Their addresses and enable bits are free, but change only in a reset,
since a change while the core runs may miss an instruction. A register
write comes only while the core is paused and `pause_i` is 1, as its
contract asks, and the `bmc` task ties `reg_we_i` to 0, since the free
write took it from 3 minutes to 29. The `cover` task keeps the write,
and reaches a step after one at step 13. It also asserts that no
instruction at an enabled breakpoint retires without a stop first, but
as the first step after `pause_i` was 1. The pipeline is too deep for k-induction without many more invariants, so its `bmc` task
checks only the first 12 cycles after reset. They hold a first store,
a pause, a halt, and a pause after a watchpoint's hit, at step 10. The
first step after a pause comes later, as the go on fetches from R15
again, so the `cover` task runs for 14 cycles and reaches it at step 12.
So the `bmc_paused` task checks 12 cycles from a core that the reset
leaves paused, as a pause on `pause_i` does, with the generic `G_PAUSED`
of the core, which only the formal checks set. Its first step after the
go on comes at step 9, and a pause after it at step 11, so its bound
holds the exemption of that step from a breakpoint and the report before
the next pause. Its `cover_paused` task shows them within 13 cycles. The
rules of a halted core and the report after a pause hold for every cycle
through `formal_pipe_write`. The 12 cycles take 3 minutes with Yosys 0.56
and its ABC, 5 beside the other jobs of `make formal`, and each further
cycle many times more. ABC refuses the
undefined bits that a read out of an index's range gives, which the
simulation never reaches, so the task makes them free in every cycle, as
`wb_dmux.sby` does. The simulation tests check the same assertions on
every run.

`formal_perf` checks the performance counters against a model in the
wrapper: three 64-bit counters, one of every cycle with `run_i` high, one of the cycles
with `instret_i` high, and one of microseconds at a clock of 1.5 MHz, which
the model counts as two in every three cycles, without `perf`'s
accumulator, so that the proof checks its arithmetic, the four event
counters, from a free retire report and a free data bus, with the rule for
a jump spelled out from the bits apart from `writes_r15`, and a snapshot of
each, which a read of its low word takes. It asserts that the port never stalls, that it acknowledges
each request in the next cycle (`wb_slave_check`), and that a read returns the low word of
its counter, the high word of its snapshot, or 0 for a spare word. So a
read of `CYCLE_HI` returns the high word of the counter as it was at the
last read of `CYCLE_LO`, also when the low word wrapped in between, and
writes change nothing. Its `prove` task uses PDR, which finds the
invariant that the counters equal the model, so `perf` needs no
`G_FORMAL`. It takes about a minute. The `cover` task starts the counters
near a wrap, with `G_RESET`, and shows a read of `CYCLE_HI` after one.

`formal_fetch_stats` connects two fetch statistics to the same inputs,
one with `G_ENABLE` true and one with it false. Both ports never stall
and acknowledge each request in the next cycle (`wb_slave_check`), and every read of the
one without counters returns 0. The other properties are in
`src/fetch_stats.vhd` under `G_FORMAL`, because they name its counters. A
read returns the word as it is in the cycle the read is accepted. A cycle
counted adds one to `FS_CYCLES` and to the bin of its cause, a flush to
the bin of its cause, and each event to its counter. Stopped counters
keep their values, a write of 1 to `FS_CTRL` starts them without a clear,
and a clear or a reset clears them. The invariant is that the causes sum
to `FS_CYCLES`. Ghost counters in a binary tree over the 14 causes,
padded to 16 bins, count the cycles of each subtree. The root is asserted
to be `FS_CYCLES`, and each node the sum of its two children, which gives
the sum of the causes without any one assertion adding 14 counters.
There is no assumption but the reset. Boolector proves it all by
k-induction.

`formal_debug_link` checks the debug link from the host, the side client,
the program, the core, and the board, with every input free. It assumes a Wishbone
slave as `wb_master_check` does, and a core whose halt ends only by a
reset, by `hold_o` or by `rst_i`, and a pause that lasts while `pause_o` is
high and the core is not reset. It asserts that the master keeps to the
rules of `wb_master_check` with one access at a time, only while
`hold_o`, `halted_i`, or `paused_i` is high, and never while `clear_o` is high; that
`con_in_valid_o` is high at most one cycle in three, only while the
program ran and `free_i` was not 0 the cycle before; that `clear_o` stays
high until `clear_done_i`; that `tx_valid_o` and `tx_data_o` hold until
the host takes the byte, and a console byte taken is the next one out;
and that `eoi_o` rises only after a break, falls only at a start, at reset,
or after `rx_resume_i`, and is low in the cycle after `rx_resume_i`. The
properties under `G_FORMAL` in `src/debug_link.vhd` name its
registers: `pause_r` is low for exactly one cycle per step, only after a
cycle in which the link owned the paused core, and the link owns nothing
while it steps. A parser of the bytes the host takes asserts that every packet
is whole, a known tag, upper-case hex digits, `#`, and the right
checksum, that a console byte goes out only between packets, and that no
answer starts during a clear that the host started. `rx_ready_o` is low only for 2 cycles after
a byte, for the write of a data word, which waits for the Wishbone
access, and for the side client's access or a clear that it started
only, for a tag that waits for an answer or a
clear, and for a console byte that waits for room. That wait comes only
with `rx_flow_i` high, and ends after `G_WAIT` cycles at most. A read of R0 to R15 while the processor runs returns the core's
register of that cycle. The side client gets one `side_done_o` for each
request taken, `side_err_o` only for a word that is not a debug register
while the processor runs, and no request is taken while one is open or
the host asks. `hold_o` and `rom_hide_o` change only on a write to the control
register, at the end of a clear, or at reset, and `pause_o` also at a stop
of the core's own, which it then raises unless the processor is held. With
two breakpoints, their registers change only on a write and at reset, the
entries from `G_BREAKS` up stay 0, and the stop register names one of the
two. Invariants tie the
receiver, the accesses, the sender, and the parser together, so that
k-induction of depth 4 proves it all in a few seconds. `G_TIMEOUT` is 3
and `G_WAIT` 2, so both are reached.
`prove_held` repeats the proof for a system without a ROM that boots
held, `G_HAS_ROM` false and `G_BOOT_HELD` true, where `rom_hide_o` is
always 1. The `cover` task, with the side
client tied off by `G_SIDE`, shows a write to
the memory, a stalled request, an `h`, an `o`, the `p` of a stop of the
core's own, a console byte for the program, one that waited for room and
then went to the program or was lost, and the end of a clear, within
70 cycles. `cover_side` shows a side access of the memory and a refusal. A read of the memory
needs a whole `R` and the start of its answer, about 90 cycles, so
`wb_master_check` leaves its read cover out with `G_COVER_READ`, and the
simulation tests show the read.

The proof does not cover everything the debug link promises. Console bytes
that the host sends after a halt are dropped (DEBUG.md §1), but
`con_in_valid_o` is asserted only against the hold and the end of the
input, not against `halted_i`, so only `tb_debug_link` checks the drop.
No cover reaches a `p`, a step, or a read of the memory. Contract (e) is
assumed of the core, and not proven of the pipelined core as a whole.

`formal_mpu` checks the bus port of the math unit with a count of the
ACKs owed: at most one, an ACK only when one is owed, STALL high exactly
while a read waits for its ACK, and an ACK in the next cycle for a write
and for a read of an operand or a spare word. The other properties are in
`src/mpu.vhd` under `G_FORMAL`. Shadow operands follow the writes. A
read waits no longer than its unit takes, so every request gets its ACK,
at most 34 cycles after it is accepted for the 32-bit half and 66 for the
64-bit half.
When a read of a result gets its data, the unit has computed it from the
operands as they are then, which a write cannot change while the read
waits. For the products, ghost copies of the operands follow them through
the multiplier's two registers. Neither Yices nor Boolector can compare
two 32-bit multipliers, not even without registers, so the lemma of
the signed correction below is proven by hand, and `tb_mpu` checks them on samples. For the
quotients and remainders, each of the four dividers has the loop
invariant of a restoring divider, with ghosts of the quotient bits found,
the dividend bits shifted out, and their product, which the ghosts form
by shift and add. So the solver needs no multiplier, and the proof shows
for every pair of operands that A = M + R with R < B, where M is Q times
B by shift and add, and Q and R of DEVICES.md §2 for B = 0; for the
signed results, the same on the magnitudes, the signs of DEVICES.md §2,
and the special case of the most negative number divided by −1; and the
same for C and D. The bit counts are checked against their meaning: CLZ
names a 1 bit with only 0 bits above it, CTZ one with only 0 bits below
it, both 32 for 0, and POPCNT is the sum of the bits one at a time. The
square root has the loop invariant of a root that takes 2 bits a step,
with ghosts of the radicand bits shifted in, p, and of Q², m, which the
ghost forms by shift and add: p = m + R with R ≤ 2Q. So at the end
C = Q² + R with R ≤ 2Q, which is Q² ≤ C < (Q + 1)²: Q = floor(√C).
Boolector proves it all by k-induction in about 2 minutes; Yices takes
minutes for one divider alone. The covers show a read that waits for
each kind of unit, and reads that wait the longest a division or a
square root takes.

The three lemmas, proven by hand:

- **Shift and add multiplies: M = Q × B.** A start clears the ghosts q
  and m of a divider, and a write to the divisor also starts it, so the
  divisor d is the same in every step between two starts. A step that
  finds the quotient bit t sets q to 2q + t and m to 2m + t·d; a skip of
  8 steps sets q to 2⁸q and m to 2⁸m. If m = q·d before a step, then
  after it m = 2q·d + t·d = (2q + t)·d, and after a skip
  m = 2⁸q·d. So m = q·d modulo 2²ᴺ, the width of the ghosts, from the
  start on. After k steps q has k bits, so q < 2ᴺ and q·d < 2²ᴺ, and m
  = q·d exactly. At the end, A = M + R is A = Q·B + R.
- **Shift and add squares: m = Q².** A start clears the ghost m and Q.
  A step that finds the bit t of the root sets Q to 2Q + t, and m to 4m
  if t = 0, or to 4m + 4Q + 1 if t = 1. If m = Q² before the step, then
  after it m = 4Q² = (2Q)², or 4Q² + 4Q + 1 = (2Q + 1)². So m = Q²
  modulo 2⁶⁶, the width of the ghost, from the start on. Q has 32 bits,
  so Q² < 2⁶⁴ and m = Q² exactly. At the end, C = m + R is C = Q² + R.
- **The signed correction.** For 32-bit words A and B with sign bits a
  and b, the signed values are A − 2³²a and B − 2³²b, and their product
  is A·B − 2³²(a·B + b·A) + 2⁶⁴a·b. Modulo 2⁶⁴ the last term goes, and
  subtracting a multiple of 2³² leaves the low word as it is, so the low
  word of the signed product is that of the unsigned one, and the high
  word is the unsigned high word minus B if a = 1 and minus A if b = 1,
  modulo 2³². That is what `p_multiply` computes from `mul_r`, which is
  A·B by the definition of `*` in `numeric_std_unsigned`.

`formal_fpu` checks the FPU with a free stand-in for its arithmetic
unit, which `src/fpu.vhd` puts in place of `src/fpu_unit.vhd` under
`G_FORMAL`: it ends an operation in any cycle after the start, with any
result and any flags. So the proofs cover the bus and the stack, and
`tb_fpu` and `tb_fpu_unit` check the values. `prove` checks the bus port
for every command, with a count of the ACKs owed: they are those of the
requests the FPU holds in its two registers, of the one it
acknowledges, and of a read of X_S or X_W that waits for the unit, so at
most three, and each request gets one ACK, in order. A queue of the
requests accepted and not yet served must hold what the two registers
hold. Its invariants say that each state, and each state to return to,
is one there is, that the registers of X and Y hold the two slots at the
top of the stack, or the canonical NaN where the stack has none, and
that the flag kept with a request matches its data. A reset leaves no
function running: the cycle after it,
the FPU is idle and runs no steps. The properties are in `src/fpu.vhd`, as they name its
registers; `formal_fpu` has the assumptions on the master. `prove_stack`,
with the generic `G_STACK` of both,
lets the master write only the commands of the stack, NOP, CLEAR, DUP,
DROP, SWAP, OVER, and PICK, with any n, and not X_S or X_W. A model of
§11.4 then keeps the stack as values that shift, X first, with the
depth and the flags, and applies the oldest request of the queue when
the FPU serves it. Whenever no command runs, the ring must hold the
model's values, from X down to the depth, and the FPU the model's depth
and flags. Invariants say that the requests in the queue are of the
stack, and name the states a command of the stack passes through.
Boolector proves `prove` in seconds and `prove_stack` by k-induction of
depth 5 in about 12 minutes, or 20 beside other jobs. The covers show a read of
X_W that waits for the unit, a write that waits for a command, and
three ACKs owed at once.

`formal_opm` checks the sound with free stand-ins for its sample clock
and its engine, which `src/opm.vhd` puts in place of the accumulator
and `src/opm_engine.vhd` under `G_FORMAL`: a sample is due in any
cycle, and the engine is ready again in any cycle after a start or a
reset. It assumes what the simulation asserts, that a sample is due
only once the one before it has started. So the proof covers the bus
and the FIFO, and `tb_opm` checks the samples and their rate. With a
count of the ACKs owed, it asserts that at most one is owed, that an
ACK comes only when one is, that STALL is high exactly while a write is
held, and that every other request is acknowledged in the next cycle.
A write is held only while the FIFO is full, or was full in the cycle
before, when a sample took a write from it. A held write goes in at the
latest in the cycle after the next sample, and is acknowledged in the
cycle after it goes in. How long that is, at most a sample's time, is
the sample clock's, which `tb_opm` checks. A reset leaves no request held and no ACK. `prove`
runs with the FIFO of 64 writes, and `cover`, with `G_FIFO_BITS` 2, a
FIFO of 4, shows a held write that ends with its ACK at a sample, a
write that goes into the FIFO that a reset by a program emptied, and a
sample. The properties are in `src/opm.vhd`, as they name its
registers; `formal_opm` has the assumptions on the master.

`formal_pcm` checks the sample player with its own sample clock, as the
bus does not depend on it, and asserts what `formal_opm` does of the
sound. A held write also needs the rate not 0, so that a sample
comes, and the rate is 0 or 1000 to 48000. `prove` runs with the FIFO
of 4096 samples at 100 MHz, and `cover` with a FIFO of 4 at 1 MHz, so
that a sample comes 21 cycles after a write of the rate 48000. It shows a held write that
ends with its ACK at a sample, a write to a full FIFO that the rate 0
drops, and a write after a reset by a program.
