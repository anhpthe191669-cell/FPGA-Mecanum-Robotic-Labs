// ============================================================================
//  report_uart.v - Print USB packets over UART (115200 8N1) for debugging / bit inspection
//
//    "USB OK"                                         after enumeration completes
//    "X: 00 14 10 00 00 00 00 80 FF 7F 00 00 00 00"   Xbox 360: 14-byte block
//    "W: 08 80 00 00 00 00 00 00"                     Wireless Xbox: status packet
//    "P: 7F 7F 7F 7F 7F 0F 00 00"                     HID gamepad
//    "K: 00 00 52 00 00 00 00 00"                     Keyboard
//  Packets arriving while printing are dropped (UART is slower than USB).
// ============================================================================
module report_uart #(
    parameter integer CLK_HZ = 60_000_000,
    parameter integer BAUD   = 115_200
)(
    input  wire         clk,
    input  wire         rst,
    input  wire         configured,
    input  wire         ev,
    input  wire [7:0]   ev_kind,
    input  wire [3:0]   ev_n,
    input  wire [111:0] ev_blk,
    output reg          tx
);
    localparam integer DIV = (CLK_HZ + BAUD / 2) / BAUD;

    function [7:0] hexc; input [3:0] n; begin
        hexc = (n < 4'd10) ? (8'h30 + n) : (8'h37 + n);
    end endfunction

    reg [111:0] blk;
    reg [7:0]   kind;
    reg [3:0]   nb;
    reg         msg_ok, busy, cfg_d;
    reg [5:0]   idx;

    reg  [7:0]  ch;
    reg  [5:0]  last;
    wire [5:0]  ofs  = idx - 6'd3;
    wire [3:0]  bsel = ofs / 6'd3;
    wire [1:0]  cpos = ofs % 6'd3;
    wire [7:0]  cur_b = blk[{bsel, 3'b000} +: 8];
    wire [5:0]  n3   = {2'b00, nb} * 6'd3;
    always @* begin
        if (msg_ok) begin
            last = 6'd7;
            case (idx)
                6'd0: ch = "U"; 6'd1: ch = "S"; 6'd2: ch = "B"; 6'd3: ch = " ";
                6'd4: ch = "O"; 6'd5: ch = "K"; 6'd6: ch = 8'h0D; default: ch = 8'h0A;
            endcase
        end else begin
            last = n3 + 6'd3;
            if      (idx == 6'd0)          ch = kind;
            else if (idx == 6'd1)          ch = ":";
            else if (idx == 6'd2)          ch = " ";
            else if (idx == n3 + 6'd2)     ch = 8'h0D;
            else if (idx == n3 + 6'd3)     ch = 8'h0A;
            else case (cpos)
                2'd0:    ch = hexc(cur_b[7:4]);
                2'd1:    ch = hexc(cur_b[3:0]);
                default: ch = " ";
            endcase
        end
    end

    reg [15:0] bcnt;
    reg [3:0]  bitn;
    reg [9:0]  sh;
    reg        sending;
    always @(posedge clk) begin
        if (rst) begin
            tx <= 1'b1; busy <= 1'b0; sending <= 1'b0; cfg_d <= 1'b0;
        end else begin
            cfg_d <= configured;
            if (!busy) begin
                if (configured && !cfg_d) begin
                    msg_ok <= 1'b1; idx <= 6'd0; busy <= 1'b1;
                end else if (ev) begin
                    blk <= ev_blk; kind <= ev_kind; nb <= ev_n; msg_ok <= 1'b0;
                    idx <= 6'd0; busy <= 1'b1;
                end
            end else if (!sending) begin
                sh <= {1'b1, ch, 1'b0}; bitn <= 4'd0; bcnt <= 16'd0; sending <= 1'b1;
            end else begin
                tx <= sh[0];
                if (bcnt == DIV - 1) begin
                    bcnt <= 16'd0; sh <= {1'b1, sh[9:1]};
                    if (bitn == 4'd9) begin
                        sending <= 1'b0;
                        if (idx == last) busy <= 1'b0; else idx <= idx + 6'd1;
                    end else
                        bitn <= bitn + 4'd1;
                end else
                    bcnt <= bcnt + 16'd1;
            end
        end
    end
endmodule
