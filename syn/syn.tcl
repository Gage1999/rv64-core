# Design Compiler synthesis of rv64_asic_top on SAED32, started by run_syn.sh
# Environment: SAED32_LIB, RTL_DIR, OUT_DIR, PERIOD, CORNER, VT

foreach name {SAED32_LIB RTL_DIR OUT_DIR PERIOD CORNER VT} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        puts "ERROR: $name is not set, start this script with run_syn.sh"
        exit 1
    }
    set $name $::env($name)
}
set TOP rv64_asic_top
set REPORTS $OUT_DIR/reports
file mkdir $REPORTS $OUT_DIR/WORK

set libs {}
foreach vt [split $VT ,] {
    lappend libs $SAED32_LIB/stdcell_${vt}/db_nldm/saed32${vt}_${CORNER}.db
}
foreach lib $libs {
    if {![file exists $lib]} {
        puts "ERROR: library not found: $lib"
        exit 1
    }
}
set_app_var target_library $libs
set_app_var link_library [concat * $libs]
define_design_lib WORK -path $OUT_DIR/WORK

# The file list is shared with the other flows: one name per line, // comments
set rtl {}
set list [open $RTL_DIR/files.f]
while {[gets $list line] >= 0} {
    set line [string trim $line]
    if {$line ne "" && ![string match //* $line]} { lappend rtl $RTL_DIR/$line }
}
close $list

if {![analyze -format sverilog $rtl]} { exit 1 }
if {![elaborate $TOP]} { exit 1 }
current_design $TOP
if {![link]} { exit 1 }

source [file dirname [file normalize [info script]]]/constraints.sdc
set_fix_multiple_port_nets -all -buffer_constants
check_design > $REPORTS/check_design.rpt

compile_ultra -no_autoungroup
set_fix_hold [get_clocks clk]
compile -incremental_mapping -only_hold_time

change_names -rules verilog -hierarchy
write -format ddc -hierarchy -output $OUT_DIR/$TOP.ddc
write -format verilog -hierarchy -output $OUT_DIR/$TOP.v
write_sdc -nosplit $OUT_DIR/$TOP.sdc
write_sdf $OUT_DIR/$TOP.sdf

report_qor > $REPORTS/qor.rpt
report_area -hierarchy > $REPORTS/area.rpt
report_timing -transition_time -nets -max_paths 10 -significant_digits 3 > $REPORTS/setup.rpt
report_timing -delay_type min -max_paths 10 -significant_digits 3 > $REPORTS/hold.rpt
report_constraint -all_violators > $REPORTS/violators.rpt
report_power -hierarchy > $REPORTS/power.rpt
report_threshold_voltage_group > $REPORTS/vt.rpt

exit
