# hdl/test

The testbenches, the test programs, and the scripts that run them. [hdl/README.md](../README.md#running-the-tests) says how to run them.

| File | What it is |
|---|---|
| [tb_mem.vhd](tb_mem.vhd) | A self-checking test of the memory model, which loads [mem.bin](mem.bin) and reads [mem.input](mem.input) as its console input. |
| [tb_shift.vhd](tb_shift.vhd) | A self-checking test of the ALU and the shifter of `src/nice_pkg.vhd`: the shifter the pipelined core uses, from a prepared count, against the one the multi-cycle core uses, and the ALU against the operations written out. |
| [tb_mpu.vhd](tb_mpu.vhd) | A self-checking test of the math unit. |
| [tb_fpu.vhd](tb_fpu.vhd) | A test of the FPU, which replays the vectors of `emulator/test/fpu_vectors.py` over its bus. |
| [tb_opm.vhd](tb_opm.vhd) | A test of the sound, which replays the vectors of `emulator/test/opm_vectors.py` over its bus. |
| [tb_pcm.vhd](tb_pcm.vhd) | A self-checking test of the sample player. |
| [tb_fpu_unit.vhd](tb_fpu_unit.vhd) | A test of the FPU's arithmetic unit, which replays the vectors of [fpu_unit_vectors.py](fpu_unit_vectors.py). |
| [fpu_slow_vectors.py](fpu_slow_vectors.py) | The vectors of the slowest `DIGITS`, `SCALE10`, and `FMOD`, of the slowest of each function, and of `SIN`, `COS`, and `TAN` of huge arguments, that scans found, which `tb_fpu` adds to those of `emulator/test/fpu_vectors.py` for its bounds on cycles. |
| [fpu_unit_vectors.py](fpu_unit_vectors.py) | The vectors of `tb_fpu_unit`, from the model `emulator/test/fpu_model.py`: every operation on every operand or pair of a format of 8 bits; with `--wide`, random operands of binary64, then every distance of each shift at that width, and the products that take each bit of a product alone; or with `--odd`, `DIV`, `FMOD`, and `SQRT` on every operand or pair of a format of 8 bits whose precision is odd, as binary64's is. |
| [tb_perf.vhd](tb_perf.vhd) | A self-checking test of the performance counters. |
| [tb_perf_hz.vhd](tb_perf_hz.vhd) | A self-checking test of the microsecond counter at 33333333, 83333333, and 100000000 Hz, against the integer part of N·10⁶/`G_CLK_HZ`. |
| [tb_random.vhd](tb_random.vhd) | A self-checking test of the word of random numbers, against eSTREAM's key stream of Trivium, with pulses on its input, a write, and a reset. |
| [tb_tod.vhd](tb_tod.vhd) | A self-checking test of the clock of the time of day, at 2 MHz, so that it counts a microsecond in two cycles. |
| [tb_fetch_stats.vhd](tb_fetch_stats.vhd) | A self-checking test of the fetch statistics. |
| [mapfetch.nasm](mapfetch.nasm) | Stores to the map register of `sim/wb_mem.vhd` that are followed at once by a fetch of the words they change, on both cores, and checks itself. |
| [fstats.nasm](fstats.nasm) | A program that reads the fetch statistics on the pipelined core, and checks itself. |
| [tb_wb_dmux.vhd](tb_wb_dmux.vhd) | A self-checking test of the data bus decoder. |
| [tb_sd_regs.vhd](tb_sd_regs.vhd) | A self-checking test of the SD card controller's registers, with the test as its engine. |
| [tb_net_regs.vhd](tb_net_regs.vhd) | A self-checking test of the network station's registers. |
| [tb_eth_regs.vhd](tb_eth_regs.vhd) | A self-checking test of the port for Ethernet frames, as on a board. |
| [tb_debug_link.vhd](tb_debug_link.vhd) | A self-checking test of the debug link, with the byte streams of DEBUG.md §8 and its errors, notices, timeout, and console; the registers while the core runs; the side client beside the host; the resume of the line's input after a break; and a console byte that waits for room with `rx_flow_i`. |
| [tb_link.vhd](tb_link.vhd) | The debug link connected to a core, the data bus decoder, the memory model, and the math unit, as a board connects them. It loads and runs `test/linkecho.nasm` over the link, from `test/link_init.bin`, and steps it through a break, a resume, and a byte from the new host. |
| [linkecho.nasm](linkecho.nasm) | The program of `tb_link`, loaded over the link. It echoes each console byte, and halts at the end of the input with the number of bytes echoed in R2. |
| [link_init.bin](link_init.bin) | The memory image that `tb_link` starts with, its `G_INIT_FILE`, before the link loads `linkecho.nasm`. |
| [tb_trace.vhd](tb_trace.vhd) | A test of the trace writer, which stands in for the core and runs [trace.nasm](trace.nasm). |
| [tb_core.vhd](tb_core.vhd) | Runs a program on a core, which its generic `G_CORE` names, and writes its trace. |
| [shift.nasm](shift.nasm) | Every shift, with the counts that are hard to get right. |
| [addwave.nasm](addwave.nasm) | The program of the timing diagram of one instruction, doc/flow.tex. |
| [instret.nasm](instret.nasm) | Reads of the instruction counter right after a store, after a read, and twice in one instruction. |
| [hazard.nasm](hazard.nasm) | The hazards of MICROARCH.md §5, each with no padding. It checks itself. |
| [programs.py](programs.py) | Runs the programs in some directories on the core and on the emulator, for `make programs`. |
| [core_runs.py](core_runs.py) | Runs a program on the core, or on the emulator, for `programs.py`, in GHDL or nvc. Under make with `-j`, each run takes a token from make's jobserver first, which make gives only to a recipe line with the Makefile's `$(JOBSERVER)` in front. It writes the simulator's messages to `sim.log` in the run's directory, and stops a run whose messages pass 256 MB, which then fails with their size and their start. Run by itself, it tests that client, and the writing, the reading, and the limit of the messages, as `make run/jobserver` does. |
| [sidefx_prog.py](sidefx_prog.py) | Writes a program with every pair of side effects on one register. |
| [pcfx_prog.py](pcfx_prog.py) | Writes a program with every pair of side effects on R15. |
| [smc_prog.py](smc_prog.py) | Writes a program that stores into its own code 1 to 40 words ahead. |
| [samereg_prog.py](samereg_prog.py) | Writes a program with one register in all three fields of a shift, for every pair of source modes. |
| [latecount.nasm](latecount.nasm) | Every shift count that WRITE reduces in a cycle of its own, and every reader of such a shift's result. |
| [twocycle.nasm](twocycle.nasm) | Register destinations adjusted by one, their readers, and two-cycle jumps. |
| [r15mix.nasm](r15mix.nasm) | R15 in several fields of one instruction, as a shift count, and as a store's base. |
| [r14cond.nasm](r14cond.nasm) | SR written by side effects and adjusted destinations, then conditional instructions and reads. |
| [r0odd.nasm](r0odd.nasm) | R0 in every mode as count, source, and destination. |
| [smclate.nasm](smclate.nasm) | Stores into fetched code from late shifts and two-cycle instructions, into the constants of early jumps, and into an early jump of one word. |
| [smcskid.nasm](smcskid.nasm) | Stores into the target of an early jump while it waits in DECODE, in `dec_r` and in `skid_r`. |
| [predict.nasm](predict.nasm) | Predicted jumps in the shapes of loops: two back to back, flags from the instruction before, stores into the target, into the jump's offset, and into the word after it, and a nested loop. |
| [readorder.nasm](readorder.nasm) | The number and order of the data reads of late shifts, adjusted destinations, and skipped instructions, through the read counter. |
| [instret_late.nasm](instret_late.nasm) | The instruction counter read right after late shifts, adjusted destinations, stores, and skipped instructions. |
| [randombus.nasm](randombus.nasm) | Reads and writes the word of random numbers through `tb_core`'s bus decoder, and reads the words before and after it. Each word it reads is the count of a shift, which tells a word of the generator from a 0, and it runs with the word as memory too. |
| [todbus.nasm](todbus.nasm) | Sets and reads the clock of the time of day through `tb_core`'s bus decoder, and reads `READ_LO`, the word after it. It reads only what the emulator and a core have in common. |
| [jumpwords.nasm](jumpwords.nasm) | Jumps into constant words and to the instruction itself, with conditions on F1, and backward conditional jumps, which DECODE predicts taken. It ends at a reserved word. |
| [condlate.nasm](condlate.nasm) | Conditional late shifts, adjusted destinations in R14, `HALT` right after two-cycle flag writes, and more forms of R15. |
| [shiftjump.nasm](shiftjump.nasm) | Every shift with R15 as its destination, `0<0` among them, whose opcode is `MOVE`'s. |
| [pausepatch.nasm](pausepatch.nasm) | A word of code that `tb_core` writes while the core is paused, with its hand-checked trace in [pausepatch.expected](pausepatch.expected). |
| [breaks.nasm](breaks.nasm) | Stops at breakpoints in a loop, at a data read, at a false condition, and at a jump target. |
| [watches.nasm](watches.nasm) | Stops at each of four watchpoints: at a read and a write of one word, two reads in one step, a write of a word whose reads are not watched, a store into the math unit, and a jump through a table. |
| [storewatch.nasm](storewatch.nasm) | Stops after each of two stores in a row that hit a watchpoint, on a stalling memory, where the second store waits for room in DBUS's register (MICROARCH.md §5.3). |
| [break_stops.py](break_stops.py) | Lists the stops of a program at its breakpoints and watchpoints on the emulator, over the debug link, as `tb_core` lists the core's. |
| [bubble.nasm](bubble.nasm) | Measures the bubbles of the pipelined core with the cycle counter, and checks itself. |
| [readwait.nasm](readwait.nasm) | Data reads that wait for their condition and for an older micro-operation, which `tb_core` counts on the pipelined core. |
| [random_prog.py](random_prog.py) | Writes random programs. |
| [random_stats.py](random_stats.py) | Shows how the random programs spend their steps, and how often they make each hazard, beside the shares of MICROARCH.md §5.6. With `--test`, it checks that each hazard it shows is a row of that table, as `make run/shown` does. |
| [trace_reads.py](trace_reads.py) | Finds the first line where two traces differ, and shows the data reads of that instruction. With `--test`, it checks its decoding against words decoded by hand, as `make run/reads` does. |
| [timing_budget.py](timing_budget.py) | Compares the reports of `make timing` with the budget of the unit and the board, and warns at a miss. With `--spread` it gives the least, the median, and the most of each slack over the runs of `make timing-spread`. |
