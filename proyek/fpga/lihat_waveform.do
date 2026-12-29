# Waveform wrapper di jendela ModelSim. Jalankan dari folder fpga_de1soc:  vsim -do lihat_waveform.do
vlib work
vlog -quiet ../src/aksa_cnn_meteran.v ../src/aksa_cnn_rom.v aksa_citra_demo.v aksa_top_de1soc.v tb_top_de1soc.v
vsim -onfinish stop work.tb_top_de1soc
add wave -label CLOCK_50 clk
add wave -label KEY3_reset rst_n
add wave -label KEY0 {key[0]}
add wave -label SW -radix unsigned {sw[3:0]}
add wave -label LEDR0_siap {led[0]}
add wave -label LEDR1_menghitung {led[1]}
add wave -label LEDR9_benar {led[9]}
add wave -label digit_CNN -radix unsigned dut/digit
add wave -label label_asli -radix unsigned dut/label
add wave -label HEX0 -radix hexadecimal h0
run -all
# Setelah jendela terbuka, ketik salah satu di Transcript:
#   wave zoom range 2296us 2298600ns    (hasil citra 5, benar)
#   wave zoom range 2679us 2681500ns    (hasil citra 6, salah dikenali)
update
after 1500 {wave zoom range 2296us 2298600ns}
