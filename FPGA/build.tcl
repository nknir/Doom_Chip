cd [file dirname [file normalize [info script]]]
set_param general.maxThreads 2
read_verilog [glob *.v]
read_xdc Nexys_4_DDR_Arcade.xdc
synth_design -top arcade_switches -part xc7a100tcsg324-1
set with_debug [expr {[lindex $argv 0] eq "ila"}]
if {$with_debug} { source debug_probes.tcl }
opt_design
place_design
phys_opt_design
route_design
report_timing_summary -file timing.rpt
write_bitstream -force Nexys_Arcade_Scoreboard.bit
if {$with_debug} { write_debug_probes -force Nexys_Arcade_Scoreboard.ltx }
