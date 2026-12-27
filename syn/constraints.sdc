# Timing constraints for rv64_asic_top, period from the PERIOD variable in ns

create_clock -name clk -period $PERIOD [get_ports clk_i]
set_clock_uncertainty -setup [expr {0.05 * $PERIOD}] [get_clocks clk]
set_clock_uncertainty -hold 0.05 [get_clocks clk]

# The memories on the other side of the ports take part of the cycle
set data_inputs [remove_from_collection [all_inputs] [get_ports clk_i]]
set_input_delay -max [expr {0.4 * $PERIOD}] -clock clk $data_inputs
set_input_delay -min 0.05 -clock clk $data_inputs
set_output_delay -max [expr {0.4 * $PERIOD}] -clock clk [all_outputs]
set_output_delay -min 0.0 -clock clk [all_outputs]

set_input_transition 0.1 $data_inputs
set_load 5 [all_outputs]
