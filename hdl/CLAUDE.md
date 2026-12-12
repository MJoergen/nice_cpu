Vivado 2025.1 is installed but not on PATH: `/opt/Xilinx/2025.1/Vivado/bin/vivado`.
`hdl/Makefile` defaults `VIVADO` to that path, so `make timing` works as is.
`make timing` runs the out-of-context timing script `timing.tcl`
of `doc/review/pipeline-timing.md` (Method).

Do not edit `hdl/src` while `make test` or another target that simulates
runs: GHDL checks the timestamps of the sources, and the runs then fail
with "must be reanalysed". After a change of a source, run `make analyze`
before a lone `run/` target.
