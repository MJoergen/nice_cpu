# The out-of-context timing of a unit, as doc/review/pipeline-timing.md
# measures it: synthesis, placement, and routing of the unit alone, for
# the part of a board, with a 10 ns clock, and the worst
# register-to-register paths. The unit is the pipelined core, pipeline,
# or one that the system builds beside the core: the FPU of DEVICES.md
# §11, fpu, the sound of §12, opm, its sample player, pcm, the word of
# random numbers of §15, random, the port for Ethernet frames of §7,
# eth_regs, or the SD card controller of §5, sd_regs. The last three are
# built with NiceMonMEGA65's generics. Run it with "make timing" in hdl/,
# which runs it in the directory of the reports and prints the worst path
# of each and the groups.
#
# The arguments, all optional, are the part, the flow, the period in ns,
# the number of breakpoints, G_BREAKS, and of watchpoints, G_WATCHES
# (doc/DEBUG.md §6), 4 of each by default, the unit, pipeline by
# default, for the FPU the file of its sequences, src/fpu_seq_pkg.vhd by
# default, and whether the core has a map register, 0 by default. The FPU
# has no breakpoints or watchpoints. The core is built with no map
# register (ISA.md §8.2), as NiceMonMEGA65 builds it. With 1 it has one,
# 0xFFFFFF9D, in G_MAP_BASE and G_MAP_MASK. The flows:
#   default  the directives of Vivado's defaults
#   timing   the directives that NiceMonMEGA65 builds with: synthesis
#            PerformanceOptimized with retiming, Explore, ExtraTimingOpt,
#            AggressiveExplore, and phys_opt_design again after routing
#
# The input and output delays are 0, so the slack of a path from an input
# or to an output is the time left to the system around the unit: for the
# data bus, its address decode, its block RAMs, and its read mux. Those
# paths go to timing_in.rpt and timing_out.rpt. They leave out retire_o
# and stats_o. The trace reads retire_o in simulation alone, but on a
# board the event counters read its valid, skipped, and iw, and the fetch
# statistics read stats_o: the paths into those counters are not in this
# build, and so not in its reports. The 50 worst
# input paths of the core all start at rst_i on some parts, so
# timing_ack.rpt has its worst paths from dbus_ack_i alone. The FPU's
# inputs are its Wishbone port, whose requests come from the system's
# address decode, and its outputs go to the system's read mux and to the
# core's stall.
#
# timing_groups.rpt counts the endpoints with less than 1 ns of slack, by
# the register or port they start from and the register or port they end
# at, with the worst slack of each group. A run of the core takes about 3
# minutes with the default flow. A change elsewhere in the design moves
# the placement, and with it the slacks, by up to 1.9 ns on the MEGA65, so
# "make timing-spread" runs seven variants of the core, or of the FPU
# with its functions in other orders in the ROM (test/timing_budget.py,
# SPREAD).
set part   [expr {$argc > 0 ? [lindex $argv 0] : "xc7a200tfbg484-2"}]
set flow   [expr {$argc > 1 ? [lindex $argv 1] : "default"}]
set period [expr {$argc > 2 ? [lindex $argv 2] : 10.0}]
set breaks [expr {$argc > 3 ? [lindex $argv 3] : 4}]
set watches [expr {$argc > 4 ? [lindex $argv 4] : 4}]
set unit   [expr {$argc > 5 ? [lindex $argv 5] : "pipeline"}]
set seqpkg [expr {$argc > 6 ? [lindex $argv 6] : ""}]
set map    [expr {$argc > 7 ? [lindex $argv 7] : 0}]
set margin 1.0

if {$flow eq "default"} {
  set d_synth {}
  set d_opt   {}
  set d_place {}
  set d_phys  {}
  set d_route {}
} elseif {$flow eq "timing"} {
  set d_synth {-directive PerformanceOptimized -retiming}
  set d_opt   {-directive Explore}
  set d_place {-directive ExtraTimingOpt}
  set d_phys  {-directive AggressiveExplore}
  set d_route {-directive AggressiveExplore}
} else {
  error "unknown flow $flow, not default or timing"
}

set src [file normalize [file join [file dirname [info script]] src]]
if {$unit eq "pipeline"} {
  set d_map {}
  if {$map} {
    set d_map {-generic G_MAP_BASE=32'hFFFFFF9D -generic G_MAP_MASK=32'hFFFFFFFF}
  }
  read_vhdl -vhdl2008 [list $src/nice_pkg.vhd $src/trace_pkg.vhd $src/pipe_pkg.vhd \
    $src/pipe_fetch.vhd $src/pipe_decode.vhd $src/pipe_prepare.vhd $src/pipe_dbus.vhd \
    $src/pipe_write.vhd $src/pipeline.vhd]
  synth_design -top pipeline -part $part -mode out_of_context -generic G_BREAKS=$breaks \
    -generic G_WATCHES=$watches {*}$d_map {*}$d_synth
} elseif {$unit eq "fpu"} {
  if {$seqpkg eq ""} {
    set seqpkg $src/fpu_seq_pkg.vhd
  }
  read_vhdl -vhdl2008 [list $src/fpu_pkg.vhd $seqpkg $src/fpu_unit.vhd $src/fpu.vhd]
  synth_design -top fpu -part $part -mode out_of_context {*}$d_synth
} elseif {$unit eq "opm"} {
  read_vhdl -vhdl2008 [list $src/opm_tables_pkg.vhd $src/opm_engine.vhd $src/opm.vhd]
  synth_design -top opm -part $part -mode out_of_context {*}$d_synth
} elseif {$unit eq "pcm"} {
  read_vhdl -vhdl2008 [list $src/pcm.vhd]
  synth_design -top pcm -part $part -mode out_of_context {*}$d_synth
} elseif {$unit eq "random"} {
  read_vhdl -vhdl2008 [list $src/random.vhd]
  synth_design -top random -part $part -mode out_of_context -generic G_ENTROPY_BITS=28 \
    {*}$d_synth
} elseif {$unit eq "eth_regs"} {
  read_vhdl -vhdl2008 [list $src/eth_regs.vhd]
  synth_design -top eth_regs -part $part -mode out_of_context {*}$d_synth
} elseif {$unit eq "sd_regs"} {
  read_vhdl -vhdl2008 [list $src/sd_regs.vhd]
  synth_design -top sd_regs -part $part -mode out_of_context -generic G_BUFFER=32'hFFFB0000 \
    {*}$d_synth
} else {
  error "unknown unit $unit, not pipeline, fpu, opm, pcm, random, eth_regs, or sd_regs"
}
create_clock -period $period -name clk [get_ports clk_i]
set_input_delay -clock clk 0 [get_ports -filter {DIRECTION == IN && NAME != clk_i}]
set_output_delay -clock clk 0 [all_outputs]
opt_design {*}$d_opt
place_design {*}$d_place
phys_opt_design {*}$d_phys
route_design {*}$d_route
if {$flow eq "timing"} {
  phys_opt_design {*}$d_phys
}

set outputs [get_ports -filter {DIRECTION == OUT && NAME !~ retire_o* && NAME !~ stats_o*}]
report_utilization -file timing_util.rpt
report_timing -from [all_registers] -to [all_registers] -max_paths 50 -nworst 1 \
  -file timing.rpt
report_timing -from [all_inputs] -to [all_registers] -max_paths 50 -nworst 1 \
  -file timing_in.rpt
report_timing -from [all_registers] -to $outputs -max_paths 50 -nworst 1 \
  -file timing_out.rpt
if {$unit eq "pipeline"} {
  report_timing -from [get_ports dbus_ack_i] -to [all_registers] -max_paths 5 -nworst 1 \
    -file timing_ack.rpt
}

# The name of a group: a port without its index, or a register as unit
# and name, such as "write w_r.uop" for i_pipe_write/w_r_reg[uop][src][0][0]
# or "fpu_unit acc_r" for i_fpu_unit/acc_r_reg[3]. A register of the top
# has the unit's name. The first field of a record stays only for a start,
# since the fields of an end are many and seldom differ in their paths.
proc group_name {pin field} {
  global unit
  if {[string first / $pin] < 0} {
    return [regsub {\[.*$} $pin {}]
  }
  set cell [file dirname $pin]
  set parts [split $cell /]
  if {[llength $parts] == 1} {
    set stage $unit
    set reg $cell
  } else {
    set stage [regsub {^(.*\.)?i_(pipe_)?} [lindex $parts 0] {}]
    set reg [join [lrange $parts 1 end] /]
  }
  if {[regexp {^(.*?)_reg} $reg -> name]} {
    if {$field && [regexp {_reg\[([a-z_][a-z0-9_]*)\]} $reg -> first]} {
      set name "$name.$first"
    }
  } else {
    set name [regsub -all {\[[0-9]+\]} $reg {}]
  }
  return "$stage $name"
}

set paths [concat \
  [get_timing_paths -from [all_registers] -to [all_registers] -max_paths 100000 -nworst 1 \
    -slack_lesser_than $margin] \
  [get_timing_paths -from [all_inputs] -to [all_registers] -max_paths 100000 -nworst 1 \
    -slack_lesser_than $margin] \
  [get_timing_paths -from [all_registers] -to $outputs -max_paths 100000 -nworst 1 \
    -slack_lesser_than $margin]]
set groups [dict create]
set failing 0
set wns {}
foreach p $paths {
  set slack [get_property SLACK $p]
  set end_pin [get_property ENDPOINT_PIN $p]
  set key [list [group_name [get_property STARTPOINT_PIN $p] 1] \
    "[group_name $end_pin 0] [regsub {\[[0-9]+\]$} [regsub {^.*/} $end_pin {}] {}]"]
  if {$slack < 0} { incr failing }
  if {$wns eq "" || $slack < $wns} { set wns $slack }
  if {[dict exists $groups $key]} {
    lassign [dict get $groups $key] n worst
    dict set groups $key [list [expr {$n + 1}] [expr {min($worst, $slack)}]]
  } else {
    dict set groups $key [list 1 $slack]
  }
}
set rows {}
dict for {key value} $groups {
  lappend rows [concat $value $key]
}
set f [open timing_groups.rpt w]
puts $f "Unit $unit, part $part, flow $flow, period $period ns"
puts $f "Endpoints with less than $margin ns of slack: [llength $paths],\
  failing: $failing, worst slack: [expr {$wns eq "" ? "none" : "$wns ns"}]"
puts $f ""
puts $f [format "%9s  %9s  %-28s  %s" Endpoints "Worst ns" From To]
foreach row [lsort -real -index 1 $rows] {
  lassign $row n worst from to
  puts $f [format "%9d  %9.3f  %-28s  %s" $n $worst $from $to]
}
close $f
