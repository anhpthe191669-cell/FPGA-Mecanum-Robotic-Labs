`timescale 1ns/1ps
// Four BTS7960-style RPWM/LPWM outputs with independent wheel commands.
// M1/front-right, M2/front-left, M3/rear-right, M4/rear-left.
// Separate signed ramps per wheel prevent immediate reversal; disabling
// 'enable' gates PWM OFF immediately (does not wait for ramp).
module motor_driver #(
    parameter integer CLK_FREQ_HZ = 50_000_000,
    parameter integer PWM_FREQ_HZ = 20_000,
    parameter integer RAMP_FREQ_HZ = 1000,
    parameter integer RAMP_STEP = 2,
    parameter integer MAX_DUTY = 100,
    // 128 = 100% calibration. Adjust individual wheel gains if necessary.
    parameter [7:0] M1_GAIN = 8'd128,
    parameter [7:0] M2_GAIN = 8'd128,
    parameter [7:0] M3_GAIN = 8'd128,
    parameter [7:0] M4_GAIN = 8'd128,
    parameter [3:0] MOTOR_REVERSE_MASK = 4'b0101,
    parameter TLP_INVERT = 1'b0
)(
    input wire clk,
    input wire rst_n,
    input wire enable,
    input wire signed [8:0] m1_cmd,
    input wire signed [8:0] m2_cmd,
    input wire signed [8:0] m3_cmd,
    input wire signed [8:0] m4_cmd,
    output wire tlp_rpwm_1, output wire tlp_lpwm_1,
    output wire tlp_rpwm_2, output wire tlp_lpwm_2,
    output wire tlp_rpwm_3, output wire tlp_lpwm_3,
    output wire tlp_rpwm_4, output wire tlp_lpwm_4
);
    localparam integer PWM_DIVIDER_RAW = (CLK_FREQ_HZ + PWM_FREQ_HZ*128) / (PWM_FREQ_HZ*256);
    localparam integer PWM_DIVIDER = (PWM_DIVIDER_RAW < 1) ? 1 : PWM_DIVIDER_RAW;
    localparam integer RAMP_DIVIDER_RAW = CLK_FREQ_HZ / RAMP_FREQ_HZ;
    localparam integer RAMP_DIVIDER = (RAMP_DIVIDER_RAW < 1) ? 1 : RAMP_DIVIDER_RAW;

    reg [31:0] pwm_div_counter, ramp_counter;
    reg [7:0] pwm_counter;
    reg signed [8:0] current1, current2, current3, current4;

    function signed [8:0] clamp_duty;
        input signed [17:0] value;
        begin
            if (value > MAX_DUTY) clamp_duty = MAX_DUTY;
            else if (value < -MAX_DUTY) clamp_duty = -MAX_DUTY;
            else clamp_duty = value[8:0];
        end
    endfunction

    function signed [8:0] ramp;
        input signed [8:0] current;
        input signed [8:0] target;
        begin
            // Force an actual zero-duty interval before motor reversal, even
            // when the remaining duty is smaller than RAMP_STEP.
            if (current > 0 && target < 0) begin
                if (current <= RAMP_STEP) ramp = 9'sd0;
                else ramp = current - RAMP_STEP;
            end else if (current < 0 && target > 0) begin
                if (-current <= RAMP_STEP) ramp = 9'sd0;
                else ramp = current + RAMP_STEP;
            end else if (current < target - RAMP_STEP)
                ramp = current + RAMP_STEP;
            else if (current > target + RAMP_STEP)
                ramp = current - RAMP_STEP;
            else
                ramp = target;
        end
    endfunction

    wire signed [8:0] target1 = clamp_duty(($signed(m1_cmd) * $signed({1'b0,M1_GAIN})) >>> 7);
    wire signed [8:0] target2 = clamp_duty(($signed(m2_cmd) * $signed({1'b0,M2_GAIN})) >>> 7);
    wire signed [8:0] target3 = clamp_duty(($signed(m3_cmd) * $signed({1'b0,M3_GAIN})) >>> 7);
    wire signed [8:0] target4 = clamp_duty(($signed(m4_cmd) * $signed({1'b0,M4_GAIN})) >>> 7);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pwm_div_counter <= 32'd0;
            pwm_counter <= 8'd0;
            ramp_counter <= 32'd0;
            current1 <= 9'sd0; current2 <= 9'sd0;
            current3 <= 9'sd0; current4 <= 9'sd0;
        end else begin
            if (pwm_div_counter >= PWM_DIVIDER - 1) begin
                pwm_div_counter <= 32'd0;
                pwm_counter <= pwm_counter + 1'b1;
            end else pwm_div_counter <= pwm_div_counter + 1'b1;

            if (!enable) begin
                // A stop request forces all channels off immediately; no
                // lingering PWM while the motors decelerate mechanically.
                current1 <= 9'sd0; current2 <= 9'sd0;
                current3 <= 9'sd0; current4 <= 9'sd0;
                ramp_counter <= 32'd0;
            end else if (ramp_counter >= RAMP_DIVIDER - 1) begin
                ramp_counter <= 32'd0;
                current1 <= ramp(current1, target1);
                current2 <= ramp(current2, target2);
                current3 <= ramp(current3, target3);
                current4 <= ramp(current4, target4);
            end else ramp_counter <= ramp_counter + 1'b1;
        end
    end

    wire [7:0] pwm1 = current1[8] ? -current1 : current1;
    wire [7:0] pwm2 = current2[8] ? -current2 : current2;
    wire [7:0] pwm3 = current3[8] ? -current3 : current3;
    wire [7:0] pwm4 = current4[8] ? -current4 : current4;
    wire [3:0] duty_on = {
        enable && (pwm4 > pwm_counter), enable && (pwm3 > pwm_counter),
        enable && (pwm2 > pwm_counter), enable && (pwm1 > pwm_counter)
    };
    wire [3:0] direction_mask = MOTOR_REVERSE_MASK ^ {current4[8],current3[8],current2[8],current1[8]};
    wire [3:0] rpwm = duty_on & ~direction_mask;
    wire [3:0] lpwm = duty_on &  direction_mask;
    assign tlp_rpwm_1 = rpwm[0] ^ TLP_INVERT;
    assign tlp_lpwm_1 = lpwm[0] ^ TLP_INVERT;
    assign tlp_rpwm_2 = rpwm[1] ^ TLP_INVERT;
    assign tlp_lpwm_2 = lpwm[1] ^ TLP_INVERT;
    assign tlp_rpwm_3 = rpwm[2] ^ TLP_INVERT;
    assign tlp_lpwm_3 = lpwm[2] ^ TLP_INVERT;
    assign tlp_rpwm_4 = rpwm[3] ^ TLP_INVERT;
    assign tlp_lpwm_4 = lpwm[3] ^ TLP_INVERT;
endmodule
