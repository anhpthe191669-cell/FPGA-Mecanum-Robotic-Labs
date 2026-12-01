`timescale 1ns/1ps
// Stable multi-bit USB report transfer: source 60 MHz -> destination 50 MHz.
// Toggle request/ack handshake; drop an intermediate sample only if busy.
// Source payload remains unchanged until ack returns. Ready is separately
// synchronized by gamepad_mode_control. This is not a general purpose FIFO.
module controller_cdc (
    input wire src_clk,
    input wire dst_clk,
    input wire rst_n,
    input wire src_update,
    input wire [3:0] src_digital,
    input wire signed [7:0] src_x,
    input wire signed [7:0] src_y,
    input wire src_axis_valid,
    input wire src_back,
    output reg dst_update,
    output reg [3:0] dst_digital,
    output reg signed [7:0] dst_x,
    output reg signed [7:0] dst_y,
    output reg dst_axis_valid,
    output reg dst_back
);
    reg req = 1'b0;
    reg ack = 1'b0;
    reg ack_s1, ack_s2, req_s1, req_s2;
    reg [21:0] payload;
    always @(posedge src_clk or negedge rst_n) begin
        if (!rst_n) begin
            req <= 1'b0;
            payload <= 22'd0;
            ack_s1 <= 1'b0;
            ack_s2 <= 1'b0;
        end else begin
            ack_s1 <= ack;
            ack_s2 <= ack_s1;
            if (src_update && req == ack_s2) begin
                payload <= {src_back, src_axis_valid, src_y, src_x, src_digital};
                req <= ~req;
            end
        end
    end
    always @(posedge dst_clk or negedge rst_n) begin
        if (!rst_n) begin
            req_s1 <= 1'b0;
            req_s2 <= 1'b0;
            ack <= 1'b0;
            dst_update <= 1'b0;
            dst_back <= 1'b0;
            dst_axis_valid <= 1'b0;
            dst_y <= 8'sd0;
            dst_x <= 8'sd0;
            dst_digital <= 4'd0;
        end else begin
            req_s1 <= req;
            req_s2 <= req_s1;
            dst_update <= 1'b0;
            if (req_s2 != ack) begin
                {dst_back, dst_axis_valid, dst_y, dst_x, dst_digital} <= payload;
                dst_update <= 1'b1;
                ack <= req_s2;
            end
        end
    end
endmodule
