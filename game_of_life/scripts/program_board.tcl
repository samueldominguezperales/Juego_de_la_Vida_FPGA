# Programa la AX7Z020B por JTAG con el bitstream de reports/<tag>/
# Uso en la consola Tcl de Vivado:  set tag final ; source <ruta>/scripts/program_board.tcl
if {![info exists tag]} { set tag final }
set here [file dirname [file normalize [info script]]]
set bit  [file normalize "$here/../reports/$tag/game_of_life_top.bit"]
open_hw_manager
if {[llength [get_hw_servers -quiet]] == 0} { connect_hw_server -allow_non_jtag }
refresh_hw_server
set targets [get_hw_targets]
puts "Objetivos JTAG: $targets"
if {[llength $targets] == 0} { error "No hay tarjeta conectada por JTAG" }
current_hw_target [lindex $targets 0]
open_hw_target
set dev [lindex [get_hw_devices xc7z020*] 0]
current_hw_device $dev
set_property PROGRAM.FILE $bit $dev
program_hw_devices $dev
puts "=== Programado $dev con $bit ==="
