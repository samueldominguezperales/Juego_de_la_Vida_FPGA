# Compila el proyecto completo (sintesis + implementacion + bitstream) y
# guarda los reportes de utilizacion y timing en game_of_life/reports/<tag>/
# Uso en la consola Tcl de Vivado (con el proyecto abierto o no):
#   set tag base ; source <ruta>/scripts/build_reports.tcl
if {[info exists argv] && [llength $argv] > 0} { set tag [lindex $argv 0] }
if {![info exists tag]} { set tag build }
set here [file dirname [file normalize [info script]]]
set proj_dir [file normalize "$here/.."]
if {[catch {current_project}]} {
    open_project "$proj_dir/game_of_life.xpr"
}
set out "$proj_dir/reports/$tag"
file mkdir $out
set fp [open "$out/STATUS.txt" w]; puts $fp "RUNNING"; close $fp

reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

open_run impl_1
report_utilization    -file "$out/utilization.rpt"
report_timing_summary -file "$out/timing_summary.rpt"
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set bit [glob -nocomplain "$proj_dir/game_of_life.runs/impl_1/*.bit"]
if {$bit ne ""} { file copy -force [lindex $bit 0] "$out/game_of_life_top.bit" }
set fp [open "$out/STATUS.txt" w]
puts $fp "DONE"
puts $fp "synth: [get_property STATUS [get_runs synth_1]]"
puts $fp "impl:  [get_property STATUS [get_runs impl_1]]"
puts $fp "WNS:   $wns"
close $fp
close_design
puts "=== Reportes en $out ==="
