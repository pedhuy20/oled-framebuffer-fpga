# Run in Vivado 2022.2 with no project open. Creates a separate project.
set root [file dirname [file normalize [info script]]]
set out [file join $root project]
set repo [file dirname $root]
if {[llength [current_project -quiet]]} {error "Close the current project before sourcing create_project.tcl"}
if {[file exists $out]} {error "soc/project exists. Open the project or move the generated directory first."}
set board digilentinc.com:arty-a7-35:part0:1.1
if {![llength [get_board_parts -quiet $board]]} {error "Install the original Arty A7-35 board files ($board)"}
create_project project_oledfb_ip $out -part xc7a35ticsg324-1L
set_property board_part $board [current_project]
set_property target_language VHDL [current_project]
set_property ip_repo_paths [list [file join $repo rtl]] [current_project]
update_ip_catalog
if {![llength [get_ipdefs -all -quiet xilinx.com:user:oledfb_ip:1.0]]} {error "oledfb_ip:1.0 missing"}
# Preserve the original BD's relative gen_directory and leave the template untouched.
set bdDir [file join $out project_oledfb_ip.srcs sources_1 bd design_1_oledfb]
file mkdir $bdDir
set bdFile [file join $bdDir design_1_oledfb.bd]
file copy [file join $root design_1_oledfb.bd] $bdFile
add_files -norecurse $bdFile
open_bd_design $bdFile
set gpio [get_bd_cells axi_gpio_0]
set_property -dict [list CONFIG.C_ALL_OUTPUTS {0} CONFIG.C_ALL_INPUTS {0} CONFIG.C_GPIO_WIDTH {2}] $gpio
set_property -dict [list CONFIG.C_TRI_DEFAULT {0xFFFFFFFF} CONFIG.C_DOUT_DEFAULT {0x00000000}] $gpio
validate_bd_design
save_bd_design
if {[get_property CONFIG.C_GPIO_WIDTH $gpio] != 2 ||
    [get_property CONFIG.C_ALL_OUTPUTS $gpio] || [get_property CONFIG.C_ALL_INPUTS $gpio]} {
    error "Check axi_gpio_0: must be bidirectional, 2 bits, Custom"
}
set bd [get_files $bdFile]
generate_target all $bd
set wrappers [make_wrapper -files $bd -top]
set fd [open [lindex $wrappers 0] r]
set rtl [read $fd]
close $fd
if {![regexp -nocase {oled_gpio_tri_io\s*:\s*inout\s+std_logic_vector\s*\(\s*1\s+downto\s+0\s*\)} $rtl]} {
    error "Expected oled_gpio_tri_io(1 downto 0). Check the GPIO interface before implementation."
}
add_files -norecurse $wrappers
set_property top design_1_oledfb_wrapper [get_filesets sources_1]
add_files -fileset constrs_1 -norecurse [file join $root arty35_oled.xdc]
update_compile_order -fileset sources_1

# Simulate the same VHDL as the standalone XSim script.
set simSources [list [file join $repo rtl oledfb_ip_v1_0_S00_AXI.vhd] \
    [file join $repo rtl oledfb_ip_v1_0.vhd] [file join $repo tb tb_oledfb_ip.vhd]]
add_files -fileset sim_1 -norecurse $simSources
foreach f $simSources {
    set_property file_type {VHDL 2008} [get_files $f]
}
set_property top tb_oledfb_ip [get_filesets sim_1]
update_compile_order -fileset sim_1
puts "Project ready. Use Run Behavioral Simulation > Run All or source soc/build.tcl."
