# Clock 100 MHz pada port clk
create_clock -name clk -period 10.000 [get_ports {clk}]
derive_clock_uncertainty
