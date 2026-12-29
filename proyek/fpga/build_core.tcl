# Jalankan dari folder fpga_de1soc:  quartus_sh -t build_core.tcl
# Core saja, target 100 MHz (untuk Tabel 6.2 dan 6.3)
load_package flow
project_new aksa_cnn_meteran -overwrite
set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSEMA5F31C6
set_global_assignment -name TOP_LEVEL_ENTITY aksa_cnn_meteran
set_global_assignment -name VERILOG_FILE ../src/aksa_cnn_meteran.v
set_global_assignment -name VERILOG_FILE ../src/aksa_cnn_rom.v
set_global_assignment -name SDC_FILE ../constraints/aksa_cnn_meteran.sdc
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_core
execute_flow -compile
project_close
