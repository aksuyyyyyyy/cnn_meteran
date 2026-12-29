# Simulasi wrapper DE1-SoC. Jalankan dari folder fpga_de1soc:  vsim -c -do sim_wrapper.do
vlib work
vlog -quiet ../src/aksa_cnn_meteran.v ../src/aksa_cnn_rom.v aksa_citra_demo.v aksa_top_de1soc.v tb_top_de1soc.v
vsim -quiet work.tb_top_de1soc
run -all
quit -f
