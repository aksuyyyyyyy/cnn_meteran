# ModelSim: File > Change Directory ke folder ini, lalu ketik:  do sim.do
vlib work
vlog src/aksa_cnn_meteran.v src/aksa_cnn_rom.v src/aksa_vektor_uji.v src/tb_aksa_cnn_meteran.v
vsim work.tb_aksa_cnn_meteran
add wave clk rst_n px_valid px_data px_ready digit digit_valid
add wave dut/state dut/ch dut/acc
run -all
