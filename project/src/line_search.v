`timescale 1ns/1ps
// Weighted 5-sensor digital PID steering, active-low sensors.
// Commands are signed PWM duty (-127..127), left/right sides respectively.
// PID_UPDATE_DIV=10 at a 10 kHz control tick => 1 kHz PID updates.
module line_search #(
    parameter integer PID_UPDATE_DIV = 10,
    parameter integer BASE_DUTY = 48,
    parameter integer KP_NUM = 8,
    parameter integer KI_NUM = 1,
    parameter integer KD_NUM = 2,
    parameter integer GAIN_SHIFT = 4,
    parameter integer I_LIMIT = 160,
    parameter integer CORRECTION_LIMIT = 40,
    parameter integer SEARCH_DUTY = 32,
    parameter integer LOST_LIMIT_TICKS = 500,
    parameter integer ALL_BLACK_LIMIT_TICKS = 120
)(
    input wire clk,
    input wire rst_n,
    input wire update_en,
    input wire [4:0] sensor_out,
    output reg signed [8:0] left_cmd,
    output reg signed [8:0] right_cmd,
    output reg line_detected,
    output reg search_active,
    output reg fault_stop
);
    wire [4:0] seen = ~sensor_out;
    integer sum, count;
    integer error_now;
    integer proportional, derivative, correction;
    reg signed [15:0] last_error;
    reg signed [15:0] i_acc;
    reg last_left;
    reg [31:0] lost_count;
    reg [31:0] black_count;
    reg [31:0] update_count;
    integer next_integral;

    // Centroid of active sensors: index 0 left (-64) .. 4 right (+64).
    // Integer division is by 1..5, not by a runtime-variable divisor.
    always @* begin
        count = seen[0] + seen[1] + seen[2] + seen[3] + seen[4];
        sum = (seen[0] ? -64 : 0) + (seen[1] ? -32 : 0) +
              (seen[3] ? 32 : 0) + (seen[4] ? 64 : 0);
        case (count)
          1: error_now = sum;
          2: error_now = sum / 2;
          3: error_now = sum / 3;
          4: error_now = sum / 4;
          5: error_now = sum / 5;
          default: error_now = 0;
        endcase
        next_integral = $signed(i_acc) + (error_now >>> 3);
        if (next_integral > I_LIMIT) next_integral = I_LIMIT;
        if (next_integral < -I_LIMIT) next_integral = -I_LIMIT;
        proportional = KP_NUM * error_now;
        derivative   = KD_NUM * (error_now - $signed(last_error));
        correction = (proportional + KI_NUM * next_integral + derivative) >>> GAIN_SHIFT;
        if (correction > CORRECTION_LIMIT) correction = CORRECTION_LIMIT;
        if (correction < -CORRECTION_LIMIT) correction = -CORRECTION_LIMIT;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            left_cmd <= 9'sd0;
            right_cmd <= 9'sd0;
            line_detected <= 1'b0;
            search_active <= 1'b0;
            fault_stop <= 1'b0;
            last_error <= 16'sd0;
            i_acc <= 16'sd0;
            last_left <= 1'b1;
            lost_count <= 32'd0;
            black_count <= 32'd0;
            update_count <= 32'd0;
        end else if (update_en) begin
            if (update_count >= PID_UPDATE_DIV - 1) begin
                update_count <= 32'd0;
                if (seen == 5'b00000) begin
                    line_detected <= 1'b0;
                    i_acc <= 16'sd0;
                    last_error <= 16'sd0;
                    black_count <= 32'd0;
                    if (lost_count < LOST_LIMIT_TICKS) lost_count <= lost_count + 1'b1;
                    if (lost_count >= LOST_LIMIT_TICKS - 1) begin
                        left_cmd <= 9'sd0;
                        right_cmd <= 9'sd0;
                        search_active <= 1'b0;
                        fault_stop <= 1'b1;
                    end else begin
                        // Rotate gently by powering one side only.
                        left_cmd <= last_left ? 9'sd0 : SEARCH_DUTY;
                        right_cmd <= last_left ? SEARCH_DUTY : 9'sd0;
                        search_active <= 1'b1;
                        fault_stop <= 1'b0;
                    end
                end else if (seen == 5'b11111) begin
                    line_detected <= 1'b1;
                    search_active <= 1'b0;
                    lost_count <= 32'd0;
                    if (black_count < ALL_BLACK_LIMIT_TICKS) black_count <= black_count + 1'b1;
                    if (black_count >= ALL_BLACK_LIMIT_TICKS - 1) begin
                        left_cmd <= 9'sd0;
                        right_cmd <= 9'sd0;
                        fault_stop <= 1'b1;
                    end else begin
                        left_cmd <= BASE_DUTY;
                        right_cmd <= BASE_DUTY;
                        fault_stop <= 1'b0;
                    end
                end else begin
                    line_detected <= 1'b1;
                    search_active <= 1'b0;
                    fault_stop <= 1'b0;
                    lost_count <= 32'd0;
                    black_count <= 32'd0;
                    last_error <= error_now;
                    i_acc <= next_integral;
                    if (error_now < 0) last_left <= 1'b1;
                    if (error_now > 0) last_left <= 1'b0;
                    // Negative error -> right wheels faster -> steer left.
                    left_cmd <= BASE_DUTY + correction;
                    right_cmd <= BASE_DUTY - correction;
                end
            end else update_count <= update_count + 1'b1;
        end
    end
endmodule
