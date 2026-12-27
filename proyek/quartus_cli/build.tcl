# Jalankan dari folder quartus_cli:  quartus_sh -t build.tcl
load_package flow
project_new aksa_cnn_meteran -overwrite
set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CEBA4F23C7
set_global_assignment -name TOP_LEVEL_ENTITY aksa_cnn_meteran
set_global_assignment -name VERILOG_FILE ../src/aksa_cnn_meteran.v
set_global_assignment -name VERILOG_FILE ../src/aksa_cnn_rom.v
set_global_assignment -name SDC_FILE ../constraints/aksa_cnn_meteran.sdc
execute_flow -compile
project_close
