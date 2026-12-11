# hdl/formal

The formal checks: the checkers of the ports, and a wrapper and a SymbiYosys job for each unit that is checked. [hdl/README.md](../README.md#the-formal-checks) says how to run them and what each proves.

| File | What it is |
|---|---|
| [wb_master_check.vhd](wb_master_check.vhd) | Formal properties of a Wishbone master port. |
| [wb_slave_check.vhd](wb_slave_check.vhd) | Formal properties of a Wishbone slave port that never stalls and answers in the next cycle. |
| [core_check.vhd](core_check.vhd) | Formal properties of the ports of a core: a checker on each of its two buses, and the rules of a stopped core. |
| [formal_multicycle.vhd](formal_multicycle.vhd) | The multi-cycle core with `core_check`. |
| [multicycle.sby](multicycle.sby) | The SymbiYosys job for it. |
| [formal_random.vhd](formal_random.vhd) | The word of random numbers with checks of its bus port, and that a read never returns 0. |
| [random.sby](random.sby) | The SymbiYosys job for it. |
| [formal_tod.vhd](formal_tod.vhd) | The clock of the time of day with checks of its bus port and of what its reads return. |
| [tod.sby](tod.sby) | The SymbiYosys job for it. |
| [formal_wb_dmux.vhd](formal_wb_dmux.vhd) | The data bus decoder with checks of its master and slave ports. |
| [wb_dmux.sby](wb_dmux.sby) | The SymbiYosys job for it. |
| [formal_sd_regs.vhd](formal_sd_regs.vhd) | The SD card controller's registers with checks of their bus and engine ports. |
| [sd_regs.sby](sd_regs.sby) | The SymbiYosys job for it, with and without the held ACK. |
| [formal_net_regs.vhd](formal_net_regs.vhd) | The network station's registers with checks of their bus port and addresses. |
| [net_regs.sby](net_regs.sby) | The SymbiYosys job for it. |
| [formal_eth_regs.vhd](formal_eth_regs.vhd) | The port for Ethernet frames with checks of its bus and station ports. |
| [eth_regs.sby](eth_regs.sby) | The SymbiYosys job for it, with and without the held ACK. |
| [formal_nice_pkg.vhd](formal_nice_pkg.vhd) | The functions of `src/nice_pkg.vhd` and the block compares of `src/pipe_pkg.vhd`, against ISA.md and MICROARCH.md for every input. |
| [nice_pkg.sby](nice_pkg.sby) | The SymbiYosys job for it. |
| [formal_pipe_fetch.vhd](formal_pipe_fetch.vhd) | FETCH of the pipelined core, whose properties are in `src/pipe_fetch.vhd`. |
| [pipe_fetch.sby](pipe_fetch.sby) | The SymbiYosys job for it. |
| [formal_pipe_decode.vhd](formal_pipe_decode.vhd) | DECODE of the pipelined core, whose properties are in `src/pipe_decode.vhd`. |
| [pipe_decode.sby](pipe_decode.sby) | The SymbiYosys job for it. |
| [formal_pipe_prepare.vhd](formal_pipe_prepare.vhd) | PREPARE of the pipelined core, whose properties are in `src/pipe_prepare.vhd`. |
| [pipe_prepare.sby](pipe_prepare.sby) | The SymbiYosys job for it. |
| [formal_pipe_dbus.vhd](formal_pipe_dbus.vhd) | DBUS of the pipelined core, whose properties are in `src/pipe_dbus.vhd`. |
| [pipe_dbus.sby](pipe_dbus.sby) | The SymbiYosys job for it. |
| [formal_pipe_write.vhd](formal_pipe_write.vhd) | WRITE of the pipelined core, with the properties of its halt, its pause, its breakpoints and watchpoints, and a register write, and PREPARE's assumptions about it. |
| [pipe_write.sby](pipe_write.sby) | The SymbiYosys job for it. |
| [formal_pipeline.vhd](formal_pipeline.vhd) | The pipelined core with `core_check`. |
| [pipeline.sby](pipeline.sby) | The SymbiYosys job for it. |
| [formal_perf.vhd](formal_perf.vhd) | The performance counters with checks of their bus port against a model of the counters. |
| [perf.sby](perf.sby) | The SymbiYosys job for it. |
| [formal_fetch_stats.vhd](formal_fetch_stats.vhd) | The fetch statistics, with and without counters, whose properties are in `src/fetch_stats.vhd`. |
| [fetch_stats.sby](fetch_stats.sby) | The SymbiYosys job for it. |
| [formal_mpu.vhd](formal_mpu.vhd) | The math unit with checks of its bus port, whose other properties are in `src/mpu.vhd`. |
| [mpu.sby](mpu.sby) | The SymbiYosys job for it. |
| [formal_fpu.vhd](formal_fpu.vhd) | The FPU, with a free stand-in for its arithmetic unit, with checks of its bus port, and with `G_STACK`, of its stack, whose properties are in `src/fpu.vhd`. |
| [fpu.sby](fpu.sby) | The SymbiYosys job for it: the bus for every command (`prove`), and the bus and the stack for the commands of the stack (`prove_stack`). |
| [formal_opm.vhd](formal_opm.vhd) | The sound, with free stand-ins for its sample clock and its engine, with checks of its bus port and its FIFO, whose properties are in `src/opm.vhd`. |
| [opm.sby](opm.sby) | The SymbiYosys job for it: the proof with the FIFO of 64 writes, and the covers with a FIFO of 4. |
| [formal_pcm.vhd](formal_pcm.vhd) | The sample player with checks of its bus port and its FIFO, whose properties are in `src/pcm.vhd`. |
| [pcm.sby](pcm.sby) | The SymbiYosys job for it: the proof with the FIFO of 4096 samples, and the covers with a FIFO of 4 at 1 MHz. |
| [formal_debug_link.vhd](formal_debug_link.vhd) | The debug link with checks of its ports, whose other properties are in `src/debug_link.vhd`. |
| [debug_link.sby](debug_link.sby) | The SymbiYosys job for it: the proofs with a free side client, and the covers without one (`cover`) and with one (`cover_side`). |
