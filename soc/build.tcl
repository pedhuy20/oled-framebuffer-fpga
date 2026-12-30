# vivado -mode batch -source soc/build.tcl
set root [file dirname [file normalize [info script]]]
set out [file join $root project]
set xpr [file join $out project_oledfb_ip.xpr]
if {![llength [current_project -quiet]]} {
    if {[file isfile $xpr]} {
        open_project $xpr
    } else {
        source [file join $root create_project.tcl]
    }
}
if {[file normalize [get_property DIRECTORY [current_project]]] ne $out ||
    [get_property NAME [current_project]] ne "project_oledfb_ip"} {
    error "Close the unrelated Vivado project first."
}
set results [file join $root build]
file mkdir $results
if {[get_property STATUS [get_runs synth_1]] ne "Not started"} {
    reset_run synth_1
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
foreach run {synth_1 impl_1} {
    if {[get_property NEEDS_REFRESH [get_runs $run]] || [get_property PROGRESS [get_runs $run]] ne "100%"} {
        error "Check $run and reset outdated runs before export"
    }
}
if {![string match "*write_bitstream Complete*" [get_property STATUS [get_runs impl_1]]]} {
    error "Bitstream was not generated"
}
open_run impl_1
foreach {port pin} {oled_gpio_tri_io[0] D12 oled_gpio_tri_io[1] B11 sys_clock E3 reset C2 usb_uart_rxd A9 usb_uart_txd D10} {
    set p [get_ports $port]
    if {[get_property PACKAGE_PIN $p] ne $pin || [get_property IOSTANDARD $p] ne "LVCMOS33"} {
        error "Check $port (expected $pin LVCMOS33)"
    }
}
report_timing_summary -file [file join $results timing.rpt]
report_utilization -file [file join $results util.rpt]
report_utilization -hierarchical -file [file join $results util_hierarchical.rpt]
report_io -file [file join $results io.rpt]
report_clock_utilization -file [file join $results clock_utilization.rpt]
report_route_status -file [file join $results route_status.rpt]
report_power -file [file join $results power.rpt]
report_drc -file [file join $results drc.rpt]
report_cdc -file [file join $results cdc.rpt]
foreach metric {STATS.WNS STATS.WHS} {
    set slack [get_property $metric [get_runs impl_1]]
    if {![string is double -strict $slack] || $slack < 0} {error "Check $metric in soc/build/timing.rpt"}
}
set bit [file join [get_property DIRECTORY [get_runs impl_1]] design_1_oledfb_wrapper.bit]
file copy -force $bit $results
set xsa [file join $results design_1_oledfb_wrapper.xsa]
write_hw_platform -fixed -include_bit -force -file $xsa
puts "New XSA: $xsa"
