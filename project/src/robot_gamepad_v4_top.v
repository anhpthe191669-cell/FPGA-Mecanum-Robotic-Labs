`timescale 1ns/1ps

// ============================================================================
// ACG525 line-following robot + USB gamepad through the GPIO header - V4.
// USB: D+=C17, D-=C18. Motor pins have been moved to new locations in
// robot_gamepad_v4.cst, so the motors no longer use C17/C18.
// ============================================================================
module robot_gamepad_v4_top #(
    parameter integer CLK_FREQ_HZ       = 50_000_000,
    parameter integer CONTROL_FREQ_HZ   = 10_000,
    parameter integer FILTER_CYCLES     = 2_500,
    parameter integer PWM_FREQ_HZ       = 20_000,
    parameter [3:0] MOTOR_REVERSE_MASK = 4'b0101,
    parameter       TLP_INVERT          = 1'b0
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       mode_auto_key_n,
    input  wire       mode_manual_key_n,
    input  wire [4:0] sensor_in,

    output wire       tlp_rpwm_1,
    output wire       tlp_lpwm_1,
    output wire       tlp_rpwm_2,
    output wire       tlp_lpwm_2,
    output wire       tlp_rpwm_3,
    output wire       tlp_lpwm_3,
    output wire       tlp_rpwm_4,
    output wire       tlp_lpwm_4,
    output wire       seg7_dio,
    output wire       seg7_rclk,
    output wire       seg7_sclk,

    inout  wire       usb_dp,
    inout  wire       usb_dm,
    output wire [3:0] usb_led,
    output wire       uart_tx,
    inout  wire       i2c_scl,
    inout  wire       i2c_sda
);
    // ---------------- Line-following robot: native 50 MHz clock ----------------
    wire control_tick;
    wire [4:0] sensor_filtered;
    wire sensor_ready;
    wire auto_forward, auto_turn_left, auto_turn_left_strong;
    wire auto_turn_right, auto_turn_right_strong, auto_search, auto_search_left;

    clk_tick_gen #(.CLK_FREQ_HZ(CLK_FREQ_HZ), .TICK_FREQ_HZ(CONTROL_FREQ_HZ)) u_tick (
        .clk(clk), .rst_n(rst_n), .tick_5k(control_tick)
    );

    sensor_filter #(.FILTER_CYCLES(FILTER_CYCLES)) u_filter (
        .clk(clk), .rst_n(rst_n), .sensor_in(sensor_in),
        .sensor_out(sensor_filtered), .ready(sensor_ready)
    );

    line_search u_line (
        .clk(clk), .rst_n(rst_n), .update_en(control_tick && sensor_ready),
        .sensor_out(sensor_filtered), .forward(auto_forward), .turn_left(auto_turn_left),
        .turn_left_strong(auto_turn_left_strong), .turn_right(auto_turn_right),
        .turn_right_strong(auto_turn_right_strong), .search(auto_search), .search_left(auto_search_left)
    );

    // ---------------- USB gamepad: PLL 50 -> 60 MHz ----------------
    wire clk60, pll_lock;
    Gowin_PLL60 u_pll (.clkin(clk), .clkout0(clk60), .lock(pll_lock));

    wire usb_dp_o, usb_dm_o, usb_oe, scl_low, sda_low;
    wire controller_ready_60, controller_back_60, controller_update_60;
    wire [3:0] controller_act_60;
    wire [3:0] usb_led_raw;
    assign usb_dp  = usb_oe ? usb_dp_o : 1'bz;
    assign usb_dm  = usb_oe ? usb_dm_o : 1'bz;
    assign i2c_scl = scl_low ? 1'b0 : 1'bz;
    assign i2c_sda = sda_low ? 1'b0 : 1'bz;

    usb_input_core #(.CLK_HZ(60_000_000)) u_usb (
        .clk(clk60), .pll_lock(pll_lock),
        .dp_i(usb_dp), .dm_i(usb_dm), .dp_o(usb_dp_o), .dm_o(usb_dm_o), .oe(usb_oe),
        .led(usb_led_raw), .uart_tx(uart_tx),
        .i2c_scl_low(scl_low), .i2c_sda_low(sda_low), .i2c_sda_in(i2c_sda),
        .controller_ready(controller_ready_60), .controller_act(controller_act_60),
        .controller_start(), .controller_back(controller_back_60),
        .controller_update(controller_update_60)
    );

    // ---------------- Select AUTO or MANUAL commands ----------------
    wire manual_mode;
    wire manual_drive_enable, controller_ready_50, emergency_stop;
    wire manual_vector_valid;
    wire [7:0] man_m1_duty, man_m2_duty, man_m3_duty, man_m4_duty;
    wire [3:0] man_reverse_mask;
    gamepad_mode_control u_gamepad (
        .clk(clk), .rst_n(rst_n),
        .mode_auto_key_n(mode_auto_key_n), .mode_manual_key_n(mode_manual_key_n),
        .controller_ready_async(controller_ready_60), .controller_act_async(controller_act_60),
        .controller_back_async(controller_back_60), .manual_mode(manual_mode),
        .manual_drive_enable(manual_drive_enable), .controller_ready(controller_ready_50),
        .emergency_stop(emergency_stop),
        .manual_vector_valid(manual_vector_valid),
        .manual_m1_duty(man_m1_duty), .manual_m2_duty(man_m2_duty),
        .manual_m3_duty(man_m3_duty), .manual_m4_duty(man_m4_duty),
        .manual_reverse_mask(man_reverse_mask)
    );

    // Prevent AUTO commands from reaching motor_driver when MANUAL is
    // selected and the joystick is centered.
    wire drive_forward           = manual_mode ? 1'b0 : auto_forward;
    wire drive_turn_left         = manual_mode ? 1'b0 : auto_turn_left;
    wire drive_turn_left_strong  = manual_mode ? 1'b0 : auto_turn_left_strong;
    wire drive_turn_right        = manual_mode ? 1'b0 : auto_turn_right;
    wire drive_turn_right_strong = manual_mode ? 1'b0 : auto_turn_right_strong;
    wire drive_search            = manual_mode ? 1'b0 : auto_search;
    wire drive_search_left       = manual_mode ? 1'b0 : auto_search_left;
    wire drive_reverse           = 1'b0;

    // AUTO is fully independent of the USB gamepad. In MANUAL, motors run
    // only while the joystick/D-pad requests a valid vector; releasing it stops motion.
    wire motor_enable = manual_mode ?
                        (manual_drive_enable && manual_vector_valid && !emergency_stop) :
                        sensor_ready;

    // Speaker and marker counter removed. The seven-segment display shows
    // only the mode (0000=AUTO, 0001=MANUAL), so it cannot inhibit AUTO as before.
    wire [31:0] display_value = manual_mode ? 32'h0000_0001 : 32'h0000_0000;
    seg7_74hc595 #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ), .SHIFT_CLK_HZ(1_000_000), .DIGIT_HOLD_US(1_000)
    ) u_seg7 (
        .clk(clk), .rst_n(rst_n), .value(display_value),
        .seg7_dio(seg7_dio), .seg7_rclk(seg7_rclk), .seg7_sclk(seg7_sclk)
    );

    // AUTO: LED0/1/2 show left/center/right line detection; LED3 shows motor
    // enable. MANUAL: LED3 lights when the joystick or D-pad requests a vector.
    wire line_left   = ~sensor_filtered[0] | ~sensor_filtered[1];
    wire line_center = ~sensor_filtered[2];
    wire line_right  = ~sensor_filtered[3] | ~sensor_filtered[4];
    wire manual_command = manual_vector_valid;
    assign usb_led[0] = manual_mode ? controller_ready_50 : line_left;
    assign usb_led[1] = manual_mode ? 1'b1                : line_center;
    assign usb_led[2] = manual_mode ? motor_enable         : line_right;
    assign usb_led[3] = manual_mode ? manual_command       : motor_enable;

    motor_driver #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ), .PWM_FREQ_HZ(PWM_FREQ_HZ),
        .MOTOR_REVERSE_MASK(MOTOR_REVERSE_MASK), .TLP_INVERT(TLP_INVERT)
    ) u_motor (
        .clk(clk), .rst_n(rst_n), .enable(motor_enable),
        .manual_duty_enable(manual_mode && manual_vector_valid),
        .manual_m1_duty(man_m1_duty), .manual_m2_duty(man_m2_duty),
        .manual_m3_duty(man_m3_duty), .manual_m4_duty(man_m4_duty),
        .manual_reverse_mask(man_reverse_mask),
        .forward(drive_forward), .turn_left(drive_turn_left),
        .turn_left_strong(drive_turn_left_strong), .turn_right(drive_turn_right),
        .turn_right_strong(drive_turn_right_strong), .search(drive_search),
        .search_left(drive_search_left), .reverse(drive_reverse),
        .tlp_rpwm_1(tlp_rpwm_1), .tlp_lpwm_1(tlp_lpwm_1),
        .tlp_rpwm_2(tlp_rpwm_2), .tlp_lpwm_2(tlp_lpwm_2),
        .tlp_rpwm_3(tlp_rpwm_3), .tlp_lpwm_3(tlp_lpwm_3),
        .tlp_rpwm_4(tlp_rpwm_4), .tlp_lpwm_4(tlp_lpwm_4)
    );
endmodule
