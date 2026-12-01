set_device -name GW5A-25A GW5A-LV25UG324C2/I1
add_file src/robot_gamepad_v3_top.v
add_file src/mecanum_mix.v
add_file src/gamepad_mode_control.v
add_file src/controller_cdc.v
add_file src/clk.v
add_file src/debound.v
add_file src/seg7_74hc595.v
add_file src/line_search.v
add_file src/motor_4_banh_doc_lap.v
add_file src/usb_phy.v
add_file src/usb_host.v
add_file src/pad_decode.v
add_file src/led_ctrl.v
add_file src/report_uart.v
add_file src/font_rom.v
add_file src/oled_i2c.v
add_file src/usb_input_core.v
add_file src/gowin_pll60.v
add_file src/robot_gamepad_v3.cst
add_file src/robot_gamepad_v3.sdc
set_option -top_module robot_gamepad_v3_top
set_option -verilog_std v2001
set_option -use_cpu_as_gpio 1
set_option -use_sspi_as_gpio 1
set_option -use_i2c_as_gpio 1
set_option -output_base_name robot_gamepad_v3
run all
