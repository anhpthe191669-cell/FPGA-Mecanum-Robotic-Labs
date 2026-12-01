`timescale 1ns/1ps

// ACG525 onboard 8-digit 7-segment display driver.
// The board uses two cascaded 74HC595 devices and only 3 FPGA pins:
//   DIO  -> DS
//   RCLK -> ST_CP
//   SCLK -> SH_CP
//
// The ACG525 tutorial uses a 16-bit frame:
//   {dp_disable, seg[6:0], sel[7:0]}
//
// seg is active-low. sel is one-hot active-high.
// sel[0] displays value[3:0], ..., sel[7] displays value[31:28].
// This mapping is the reference mapping for the ACG525 board.
module seg7_74hc595 #(
    parameter integer CLK_FREQ_HZ  = 50_000_000,
    parameter integer SHIFT_CLK_HZ = 1_000_000,
    parameter integer DIGIT_HOLD_US = 1_000
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] value,

    output reg         seg7_dio,
    output reg         seg7_rclk,
    output reg         seg7_sclk
);

    localparam integer SHIFT_HALF_RAW = CLK_FREQ_HZ / (2 * SHIFT_CLK_HZ);
    localparam integer SHIFT_HALF = (SHIFT_HALF_RAW < 1) ? 1 : SHIFT_HALF_RAW;

    localparam integer HOLD_CYCLES_RAW = (CLK_FREQ_HZ / 1_000_000) * DIGIT_HOLD_US;
    localparam integer HOLD_CYCLES = (HOLD_CYCLES_RAW < 1) ? 1 : HOLD_CYCLES_RAW;

    localparam ST_LOAD   = 3'd0;
    localparam ST_DLOW   = 3'd1;
    localparam ST_DHIGH  = 3'd2;
    localparam ST_LATCH0 = 3'd3;
    localparam ST_LATCH1 = 3'd4;
    localparam ST_HOLD   = 3'd5;

    reg [31:0] div_cnt;
    reg [31:0] hold_cnt;
    reg [4:0]  bit_cnt;
    reg [2:0]  digit_index;
    reg [15:0] frame;
    reg [2:0]  state;

    function [3:0] get_digit;
        input [31:0] packed_bcd;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: get_digit = packed_bcd[3:0];
                3'd1: get_digit = packed_bcd[7:4];
                3'd2: get_digit = packed_bcd[11:8];
                3'd3: get_digit = packed_bcd[15:12];
                3'd4: get_digit = packed_bcd[19:16];
                3'd5: get_digit = packed_bcd[23:20];
                3'd6: get_digit = packed_bcd[27:24];
                default: get_digit = packed_bcd[31:28];
            endcase
        end
    endfunction

    // ACG525/common-anode segment code, active-low, {a,b,c,d,e,f,g}.
    function [6:0] seg_code;
        input [3:0] d;
        begin
            case (d)
                4'd0: seg_code = 7'b1000000;
                4'd1: seg_code = 7'b1111001;
                4'd2: seg_code = 7'b0100100;
                4'd3: seg_code = 7'b0110000;
                4'd4: seg_code = 7'b0011001;
                4'd5: seg_code = 7'b0010010;
                4'd6: seg_code = 7'b0000010;
                4'd7: seg_code = 7'b1111000;
                4'd8: seg_code = 7'b0000000;
                4'd9: seg_code = 7'b0010000;
                default: seg_code = 7'b1111111;
            endcase
        end
    endfunction

    // ACG525 selection is one-hot ACTIVE-HIGH.
    function [7:0] sel_code;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: sel_code = 8'b0000_0001;
                3'd1: sel_code = 8'b0000_0010;
                3'd2: sel_code = 8'b0000_0100;
                3'd3: sel_code = 8'b0000_1000;
                3'd4: sel_code = 8'b0001_0000;
                3'd5: sel_code = 8'b0010_0000;
                3'd6: sel_code = 8'b0100_0000;
                default: sel_code = 8'b1000_0000;
            endcase
        end
    endfunction

    wire [6:0] seg;
    wire [7:0] sel;

    assign seg = seg_code(get_digit(value, digit_index));
    assign sel = sel_code(digit_index);

    // Bit 15 (DP) = 1 to keep decimal points OFF.
    // This follows the ACG525 reference design: {1'b1, seg, sel}.
    wire [15:0] next_frame = {1'b1, seg, sel};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_cnt      <= 32'd0;
            hold_cnt     <= 32'd0;
            bit_cnt      <= 5'd15;
            digit_index  <= 3'd0;
            frame        <= 16'hFFFF;
            seg7_dio     <= 1'b0;
            seg7_rclk    <= 1'b0;
            seg7_sclk    <= 1'b0;
            state        <= ST_LOAD;
        end else begin
            case (state)
                ST_LOAD: begin
                    frame       <= next_frame;
                    bit_cnt     <= 5'd15;
                    div_cnt     <= 32'd0;
                    seg7_sclk   <= 1'b0;
                    seg7_rclk   <= 1'b0;
                    seg7_dio    <= next_frame[15];
                    state       <= ST_DLOW;
                end

                // Each bit is presented on DIO while SCLK is low, then
                // latched by a rising edge of SCLK.
                ST_DLOW: begin
                    if (div_cnt >= SHIFT_HALF - 1) begin
                        div_cnt    <= 32'd0;
                        seg7_sclk  <= 1'b1;
                        state      <= ST_DHIGH;
                    end else begin
                        div_cnt <= div_cnt + 1'b1;
                    end
                end

                ST_DHIGH: begin
                    if (div_cnt >= SHIFT_HALF - 1) begin
                        div_cnt   <= 32'd0;
                        seg7_sclk <= 1'b0;
                        if (bit_cnt == 0) begin
                            state <= ST_LATCH0;
                        end else begin
                            bit_cnt   <= bit_cnt - 1'b1;
                            seg7_dio  <= frame[bit_cnt - 1'b1];
                            state     <= ST_DLOW;
                        end
                    end else begin
                        div_cnt <= div_cnt + 1'b1;
                    end
                end

                ST_LATCH0: begin
                    if (div_cnt >= SHIFT_HALF - 1) begin
                        div_cnt    <= 32'd0;
                        seg7_rclk  <= 1'b1;
                        state      <= ST_LATCH1;
                    end else begin
                        div_cnt <= div_cnt + 1'b1;
                    end
                end

                ST_LATCH1: begin
                    if (div_cnt >= SHIFT_HALF - 1) begin
                        div_cnt     <= 32'd0;
                        seg7_rclk   <= 1'b0;
                        hold_cnt    <= 32'd0;
                        state       <= ST_HOLD;
                    end else begin
                        div_cnt <= div_cnt + 1'b1;
                    end
                end

                ST_HOLD: begin
                    if (hold_cnt >= HOLD_CYCLES - 1) begin
                        hold_cnt <= 32'd0;
                        if (digit_index == 3'd7)
                            digit_index <= 3'd0;
                        else
                            digit_index <= digit_index + 1'b1;
                        state <= ST_LOAD;
                    end else begin
                        hold_cnt <= hold_cnt + 1'b1;
                    end
                end

                default: begin
                    state <= ST_LOAD;
                end
            endcase
        end
    end

endmodule
