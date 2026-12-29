# Clock 50 MHz dari osilator board
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty
# Tombol, sakelar, LED, dan 7-segment tidak sinkron dengan clock
set_false_path -from [get_ports {RESET_N KEY[*] SW[*]}]
set_false_path -to [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
