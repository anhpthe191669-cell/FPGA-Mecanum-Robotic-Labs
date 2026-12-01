`timescale 1ns/1ps

// One-clock-cycle control tick generator.
// Default: 50 MHz system clock -> 5 kHz tick enable.
module clk_tick_gen #(
    parameter integer CLK_FREQ_HZ  = 50_000_000,
    parameter integer TICK_FREQ_HZ = 5_000
) (
    input  wire clk,
    input  wire rst_n,
    output reg  tick_5k
);

    localparam integer DIVIDER_RAW = CLK_FREQ_HZ / TICK_FREQ_HZ;
    localparam integer DIVIDER     = (DIVIDER_RAW < 1) ? 1 : DIVIDER_RAW;

    // A fixed 32-bit counter avoids the truncation warning in the original code.
    reg [31:0] counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 32'd0;
            tick_5k <= 1'b0;
        end else if (counter >= DIVIDER - 1) begin
            counter <= 32'd0;
            tick_5k <= 1'b1;
        end else begin
            counter <= counter + 1'b1;
            tick_5k <= 1'b0;
        end
    end

endmodule
