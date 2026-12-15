# hdl/src

The synthesizable VHDL: the two cores, their shared packages, and the devices. [hdl/README.md](../README.md) describes each.

| File | What it is |
|---|---|
| [multicycle.vhd](multicycle.vhd) | The multi-cycle core. |
| [pipeline.vhd](pipeline.vhd) | The pipelined core: its stages connected, and the invariants they keep. |
| [pipe_fetch.vhd](pipe_fetch.vhd) | FETCH of the pipelined core. |
| [pipe_decode.vhd](pipe_decode.vhd) | DECODE of the pipelined core. |
| [pipe_prepare.vhd](pipe_prepare.vhd) | PREPARE of the pipelined core, with its data read request. |
| [pipe_dbus.vhd](pipe_dbus.vhd) | DBUS, the data bus port of the pipelined core, with the tags and the read data of the requests in flight. |
| [pipe_write.vhd](pipe_write.vhd) | WRITE of the pipelined core, with the architectural state. |
| [pipe_pkg.vhd](pipe_pkg.vhd) | The micro-operations of the pipelined core, what each reads and writes, and WRITE's state record. |
| [nice_pkg.vhd](nice_pkg.vhd) | The parts of the ISA that the cores share: the operand fields, the register value rule, the condition, the ALU, the shifter, the flags, and the long form of each quick instruction. |
| [mpu.vhd](mpu.vhd) | The math unit of DEVICES.md §2, a Wishbone slave. |
| [fpu.vhd](fpu.vhd) | The FPU of DEVICES.md §11, a Wishbone slave: the stack, the views, and the commands, as sequences of operations of `fpu_unit.vhd`. |
| [fpu_pkg.vhd](fpu_pkg.vhd) | The operations of the FPU's arithmetic unit, and the bits of its flags. |
| [fpu_seq_pkg.vhd](fpu_seq_pkg.vhd) | The steps and constants of the FPU's functions, written by `emulator/test/fpu_seq.py --vhdl`. |
| [fpu_unit.vhd](fpu_unit.vhd) | The arithmetic unit of the FPU of DEVICES.md §11: one operation at a time, on a binary format whose widths are generics. |
| [opm.vhd](opm.vhd) | The sound of DEVICES.md §12, a Wishbone slave: the FIFO of writes, the status, and the sample clock, around `opm_engine.vhd`, with a strobe of stereo samples. |
| [opm_engine.vhd](opm_engine.vhd) | The FM synthesizer of the sound, whose registers are the YM2151's: a write, if any, and the next sample, one step at a time, as `emulator/test/opm_model.py` computes them. |
| [opm_tables_pkg.vhd](opm_tables_pkg.vhd) | The tables of the sound, written by `emulator/test/opm_tables.py --vhdl`. |
| [pcm.vhd](pcm.vhd) | The sample player of DEVICES.md §12.7, a Wishbone slave: a FIFO of 4096 stereo samples in a block RAM, the rate, and the status, with a strobe of stereo samples. |
| [perf.vhd](perf.vhd) | The performance counters of DEVICES.md §3, a Wishbone slave. |
| [random.vhd](random.vhd) | The word of random numbers of DEVICES.md §15, Trivium at 32 steps a cycle, a Wishbone slave whose generator has no reset. |
| [tod.vhd](tod.vhd) | The clock of the time of day of DEVICES.md §10, a Wishbone slave that its own reset, the system's, alone sets to 0. |
| [sd_regs.vhd](sd_regs.vhd) | The registers and the buffer of the SD card controller of DEVICES.md §5, a Wishbone slave with a port to a protocol engine, and the buffer's block for a system that decodes it. |
| [net_regs.vhd](net_regs.vhd) | The registers of the network station of DEVICES.md §6, a Wishbone slave with the addresses as outputs and the counts and status as inputs. |
| [eth_regs.vhd](eth_regs.vhd) | The port for Ethernet frames of DEVICES.md §7: the registers, the queue of frames in 256 chunks, and the send buffer, a Wishbone slave with a port to the station. |
| [fetch_stats.vhd](fetch_stats.vhd) | The fetch statistics of MICROARCH.md §8.1, counters of the causes of the pipelined core's cycles and flushes, a Wishbone slave. |
| [wb_dmux.vhd](wb_dmux.vhd) | The data bus decoder, which keeps the ACKs of several slaves in order. |
| [debug_link.vhd](debug_link.vhd) | The byte-stream part of the debug link of DEBUG.md: packets, the debug registers, notices, and a Wishbone master. It returns the core's registers live while the core runs, has a side port for a client inside the system, `rx_resume_i`, which starts the line's input anew after a break, and `rx_flow_i`, with which a console byte waits for room on a transport with flow control. |
| [trace_pkg.vhd](trace_pkg.vhd) | `t_retire`, the record in which the core reports each step to the trace writer, and `t_halt`, the type of the cores' `halt_reason_o`. |
