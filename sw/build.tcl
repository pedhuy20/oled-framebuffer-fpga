# Run from XSCT 2022.2, not Vivado.
set root [file dirname [file normalize [info script]]]
set xsa [file join $root .. soc build design_1_oledfb_wrapper.xsa]
set ws [file join $root workspace]
if {![file isfile $xsa]} {error "Run soc/build.tcl in Vivado first"}
if {[file exists $ws]} {error "sw/workspace already exists. Open that workspace or rename it first."}
setws $ws
platform create -name design_1_oledfb_wrapper -hw $xsa -proc microblaze_0 -os standalone
platform generate
app create -name oledfb_ip -platform design_1_oledfb_wrapper -domain standalone_microblaze_0 -template {Empty Application}
set dest [file join $ws oledfb_ip src]
foreach f [glob -directory [file join $root src] *.c *.h lscript.ld] {
    file copy -force $f $dest
}
app build -name oledfb_ip
puts "Open workspace $ws in Vitis. Program FPGA with the NEW bitstream before running oledfb_ip."
