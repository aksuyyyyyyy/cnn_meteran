# Simulasi wrapper DE0-CV. Jalankan dari folder fpga:  vsim -c -do sim_wrapper.do
vlib work
vlog -quiet ../src/aksa_cnn_meteran.v ../src/aksa_cnn_rom.v aksa_citra_demo.v aksa_top_de0cv.v tb_top_de0cv.v
vsim -quiet work.tb_top_de0cv
run -all
quit -f
