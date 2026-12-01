`timescale 1ns/1ps

// Four BTS7960-style RPWM/LPWM motor outputs for differential line steering.
// Wheel order assumed by this module:
//   M1 = front-right, M2 = front-left,
//   M3 = rear-right,  M4 = rear-left.
module motor_driver #(
    parameter integer CLK_FREQ_HZ = 50_000_000,
    parameter integer PWM_FREQ_HZ = 20_000,

    // Independent speed calibration for every wheel.
    // M1/M3 are on the right; M2/M4 are on the left.
    parameter [7:0] M1_FORWARD = 8'd45,
    parameter [7:0] M2_FORWARD = 8'd45,
    parameter [7:0] M3_FORWARD = 8'd45,
    parameter [7:0] M4_FORWARD = 8'd45,

    parameter [7:0] M1_INNER = 8'd15,
    parameter [7:0] M2_INNER = 8'd15,
    parameter [7:0] M3_INNER = 8'd15,
    parameter [7:0] M4_INNER = 8'd15,

    parameter [7:0] M1_OUTER = 8'd55,
    parameter [7:0] M2_OUTER = 8'd55,
    parameter [7:0] M3_OUTER = 8'd55,
    parameter [7:0] M4_OUTER = 8'd55,

    parameter [7:0] M1_SEARCH  = 8'd35,
    parameter [7:0] M2_SEARCH  = 8'd35,
    parameter [7:0] M3_SEARCH  = 8'd35,
    parameter [7:0] M4_SEARCH  = 8'd35,

    // A 1 swaps RPWM and LPWM for that motor. The car moved backward with
    // 1010, so complementing the whole mask to 0101 reverses all four wheels.
    parameter [3:0] MOTOR_REVERSE_MASK = 4'b0101,

    // Keep the FPGA pin polarity that was confirmed to make the motors run on
    // the real board. Motor direction is corrected only with the mask above.
    parameter       TLP_INVERT         = 1'b0
) (
    input  wire clk,
    input  wire rst_n,
    input  wire enable,
    // V4 mecanum: MANUAL provides independent PWM and direction for each wheel.
    input  wire       manual_duty_enable,
    input  wire [7:0] manual_m1_duty,
    input  wire [7:0] manual_m2_duty,
    input  wire [7:0] manual_m3_duty,
    input  wire [7:0] manual_m4_duty,
    input  wire [3:0] manual_reverse_mask,
    input  wire forward,
    input  wire turn_left,
    input  wire turn_left_strong,
    input  wire turn_right,
    input  wire turn_right_strong,
    input  wire search,
    input  wire search_left,
    // 1 = reverse all four wheels together; used for manual backward commands.
    input  wire reverse,

    output wire tlp_rpwm_1,
    output wire tlp_lpwm_1,
    output wire tlp_rpwm_2,
    output wire tlp_lpwm_2,
    output wire tlp_rpwm_3,
    output wire tlp_lpwm_3,
    output wire tlp_rpwm_4,
    output wire tlp_lpwm_4
);

    // 8-bit PWM with a prescaler. At 50 MHz and the default setting, the
    // realised PWM frequency is about 19.53 kHz.
    localparam integer PWM_DIVIDER_RAW =
        (CLK_FREQ_HZ + (PWM_FREQ_HZ * 128)) / (PWM_FREQ_HZ * 256);
    localparam integer PWM_DIVIDER =
        (PWM_DIVIDER_RAW < 1) ? 1 : PWM_DIVIDER_RAW;

    reg [31:0] pwm_div_counter;
    reg [7:0]  pwm_counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pwm_div_counter <= 32'd0;
            pwm_counter     <= 8'd0;
        end else if (pwm_div_counter >= PWM_DIVIDER - 1) begin
            pwm_div_counter <= 32'd0;
            pwm_counter     <= pwm_counter + 1'b1;
        end else begin
            pwm_div_counter <= pwm_div_counter + 1'b1;
        end
    end

    // Each motor has its own duty-cycle register. The four channels no longer
    // share a left-side or right-side PWM value.
    reg [7:0] duty_m1;
    reg [7:0] duty_m2;
    reg [7:0] duty_m3;
    reg [7:0] duty_m4;

    always @(*) begin
        duty_m1 = 8'd0;
        duty_m2 = 8'd0;
        duty_m3 = 8'd0;
        duty_m4 = 8'd0;

        if (enable) begin
            if (manual_duty_enable) begin
                duty_m1 = manual_m1_duty;
                duty_m2 = manual_m2_duty;
                duty_m3 = manual_m3_duty;
                duty_m4 = manual_m4_duty;
            end else if (forward) begin
                duty_m1 = M1_FORWARD;
                duty_m2 = M2_FORWARD;
                duty_m3 = M3_FORWARD;
                duty_m4 = M4_FORWARD;
            end else if (turn_left) begin
                duty_m1 = M1_OUTER;
                duty_m2 = M2_INNER;
                duty_m3 = M3_OUTER;
                duty_m4 = M4_INNER;
            end else if (turn_left_strong) begin
                duty_m1 = M1_OUTER;
                duty_m2 = 8'd0;
                duty_m3 = M3_OUTER;
                duty_m4 = 8'd0;
            end else if (turn_right) begin
                duty_m1 = M1_INNER;
                duty_m2 = M2_OUTER;
                duty_m3 = M3_INNER;
                duty_m4 = M4_OUTER;
            end else if (turn_right_strong) begin
                duty_m1 = 8'd0;
                duty_m2 = M2_OUTER;
                duty_m3 = 8'd0;
                duty_m4 = M4_OUTER;
            end else if (search) begin
                // Pivot using one side only. This avoids reversing a motor
                // abruptly and therefore avoids a shoot-through transition.
                if (search_left) begin
                    duty_m1 = M1_SEARCH;
                    duty_m2 = 8'd0;
                    duty_m3 = M3_SEARCH;
                    duty_m4 = 8'd0;
                end else begin
                    duty_m1 = 8'd0;
                    duty_m2 = M2_SEARCH;
                    duty_m3 = 8'd0;
                    duty_m4 = M4_SEARCH;
                end
            end
        end
    end

    // Four independent PWM comparisons. The counter may be shared because
    // each channel still has its own duty threshold.
    wire [3:0] motor_pwm;
    wire [3:0] rpwm_logic;
    wire [3:0] lpwm_logic;

    assign motor_pwm[0] = (duty_m1 != 8'd0) && (pwm_counter < duty_m1);
    assign motor_pwm[1] = (duty_m2 != 8'd0) && (pwm_counter < duty_m2);
    assign motor_pwm[2] = (duty_m3 != 8'd0) && (pwm_counter < duty_m3);
    assign motor_pwm[3] = (duty_m4 != 8'd0) && (pwm_counter < duty_m4);

    // AUTO uses a shared reverse signal as in V3. MANUAL XORs each wheel's
    // reversal mask bit with its base mechanical polarity for mecanum motion.
    wire [3:0] direction_mask = manual_duty_enable
                              ? (MOTOR_REVERSE_MASK ^ manual_reverse_mask)
                              : (reverse ? ~MOTOR_REVERSE_MASK : MOTOR_REVERSE_MASK);
    assign rpwm_logic = motor_pwm & ~direction_mask;
    assign lpwm_logic = motor_pwm &  direction_mask;

    assign tlp_rpwm_1 = rpwm_logic[0] ^ TLP_INVERT;
    assign tlp_lpwm_1 = lpwm_logic[0] ^ TLP_INVERT;
    assign tlp_rpwm_2 = rpwm_logic[1] ^ TLP_INVERT;
    assign tlp_lpwm_2 = lpwm_logic[1] ^ TLP_INVERT;
    assign tlp_rpwm_3 = rpwm_logic[2] ^ TLP_INVERT;
    assign tlp_lpwm_3 = lpwm_logic[2] ^ TLP_INVERT;
    assign tlp_rpwm_4 = rpwm_logic[3] ^ TLP_INVERT;
    assign tlp_lpwm_4 = lpwm_logic[3] ^ TLP_INVERT;

endmodule
