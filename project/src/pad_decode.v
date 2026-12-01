// ============================================================================
//  pad_decode.v - Decode USB packets -> shared button state + display data
//
//  Boot keyboard  : arrow keys (up, down, left, right)
//  HID gamepad    : DragonRise 0079:0006 (8 bytes; D-pad hat/axes, buttons 1-4, SELECT/START)
//  Xbox 360       : 14-byte gamepad data block (xpad / XInput):
//      wired      : packet starts at byte 0 (byte0 = 0x00, byte1 = 0x14)
//      wireless   : byte1 = 0x01, block starts at byte 4 (29-byte packet)
//    block[2]: bit0 up 1 down 2 left 3 right 4 START 5 BACK 6 LS 7 RS
//    block[3]: bit0 LB 1 RB 2 GUIDE 4 A 5 B 6 X 7 Y
//    block[4] LT, [5] RT, [6..7] LX, [8..9] LY, [10..11] RX, [12..13] RY (int16 LE)
//
//  LED mapping (act[3:0] -> LED3..LED0):
//    Xbox 360 : up/Y -> LED0, down/A -> LED1, left/X -> LED2, right/B -> LED3 (button positions)
//               (left-stick displacement beyond half scale also counts as a direction)
//    HID pad  : up/button1 -> LED0, down/button2 -> LED1, left/button3 -> LED2, right/button4 -> LED3
//    Keyboard : up, down, left, right -> LED0..LED3
//    START = disable all blinking, BACK/SELECT = toggle all blinking
// ============================================================================
module pad_decode (
    input  wire         clk,
    input  wire         rst,
    input  wire [2:0]   dev_type,
    input  wire         report_valid,
    input  wire [255:0] report,
    input  wire [6:0]   rep_len,
    // ---- LED outputs ----
    output reg          upd,          // pulse: new button state
    output reg  [3:0]   act,
    // Drive-only buttons (no stick-to-digital quantization).
    output reg  [3:0]   digital_act,
    output reg  signed [7:0] axis_x, axis_y, // up/right positive
    output reg          axis_valid,
    output reg          sel,
    output reg          sta,
    // ---- OLED outputs ----
    output reg  [3:0]   st_dir,       // {right, left, down, up}
    output reg  [3:0]   st_hb,        // HID gamepad: buttons 4..1
    output reg  [15:0]  st_xb,        // Xbox: {block[3], block[2]}
    output reg  [7:0]   st_lt, st_rt,
    output reg  [7:0]   st_lx, st_ly, st_rx, st_ry,   // high bytes of the axis values
    output reg  [111:0] st_blk,       // 14 bytes: HID = raw packet, Xbox = gamepad block
    // ---- UART outputs ----
    output reg          ev,           // pulse: packet available for printing
    output reg  [7:0]   ev_kind,      // "K" "P" "X" "W"
    output reg  [3:0]   ev_n,         // number of bytes to print (8 or 14)
    output reg  [111:0] ev_blk
);
    localparam [2:0] DT_KBD = 3'd1, DT_HID = 3'd2, DT_X360 = 3'd3, DT_X360W = 3'd4;

    wire [7:0] r0 = report[ 7: 0], r1 = report[15: 8], r2 = report[23:16], r3 = report[31:24],
               r4 = report[39:32], r5 = report[47:40], r6 = report[55:48], r7 = report[63:56];

    // ---------------- keyboard ----------------
    function has_key;
        input [63:0] r;
        input [7:0]  k;
        begin
            has_key = (r[23:16] == k) | (r[31:24] == k) | (r[39:32] == k) |
                      (r[47:40] == k) | (r[55:48] == k) | (r[63:56] == k);
        end
    endfunction
    wire [3:0] k_dir = { has_key(report[63:0], 8'h4F), has_key(report[63:0], 8'h50),
                       has_key(report[63:0], 8'h51), has_key(report[63:0], 8'h52) };
    wire       k_rollover = (r2 == 8'h01);

    // ---------------- HID gamepad (DragonRise) ----------------
    wire [3:0] hat   = r5;
    wire       hat_v = (hat <= 4'd7);
    wire [3:0] p_dir = {
        (hat_v && (hat == 4'd1 || hat == 4'd2 || hat == 4'd3)) | (r0 > 8'hBF) | (r3 > 8'hBF),
        (hat_v && (hat == 4'd5 || hat == 4'd6 || hat == 4'd7)) | (r0 < 8'h40) | (r3 < 8'h40),
        (hat_v && (hat == 4'd3 || hat == 4'd4 || hat == 4'd5)) | (r1 > 8'hBF) | (r4 > 8'hBF),
        (hat_v && (hat == 4'd7 || hat == 4'd0 || hat == 4'd1)) | (r1 < 8'h40) | (r4 < 8'h40) };
    wire [7:0] b5 = r5, b6 = r6;
    wire [3:0] p_btn = b5[7:4];
    wire [3:0] p_hat = {
        (hat_v && (hat == 4'd1 || hat == 4'd2 || hat == 4'd3)),
        (hat_v && (hat == 4'd5 || hat == 4'd6 || hat == 4'd7)),
        (hat_v && (hat == 4'd3 || hat == 4'd4 || hat == 4'd5)),
        (hat_v && (hat == 4'd7 || hat == 4'd0 || hat == 4'd1))
    };
    wire signed [8:0] hid_x = $signed({1'b0, r0}) - 9'sd128;
    wire signed [8:0] hid_y = 9'sd128 - $signed({1'b0, r1});


    // ---------------- Xbox 360 ----------------
    wire       xw_pad = (rep_len >= 7'd18) && (r1 == 8'h01) && (r4 == 8'h00);
    wire       xc_pad = (rep_len >= 7'd14) && (r0 == 8'h00);
    wire       x_pad  = (dev_type == DT_X360W) ? xw_pad : xc_pad;
    wire [111:0] xblk = (dev_type == DT_X360W) ? report[32 +: 112] : report[0 +: 112];
    wire [7:0] xb2 = xblk[16 +: 8], xb3 = xblk[24 +: 8];
    wire [15:0] lx = xblk[48 +: 16], ly = xblk[64 +: 16];
    wire [15:0] rx = xblk[80 +: 16], ry = xblk[96 +: 16];
    wire [3:0] x_dir = {
        xb2[3] | (lx[15:14] == 2'b01),       // right (LX >= +16384)
        xb2[2] | (lx[15:14] == 2'b10),       // left  (LX <  -16384)
        xb2[1] | (ly[15:14] == 2'b10),       // down  (LY <  -16384)
        xb2[0] | (ly[15:14] == 2'b01) };     // up    (LY >= +16384)
    wire [3:0] x_face = { xb3[5], xb3[6], xb3[4], xb3[7] };
    wire [3:0] x_buttons = xb2[3:0] | x_face;   // {B, X, A, Y}

    always @(posedge clk) begin
        upd <= 1'b0;
        ev  <= 1'b0;
        if (rst) begin
            act <= 4'd0; sel <= 1'b0; sta <= 1'b0;
            digital_act <= 4'd0;
            axis_x <= 8'sd0; axis_y <= 8'sd0; axis_valid <= 1'b0;
            st_dir <= 4'd0; st_hb <= 4'd0; st_xb <= 16'd0;
            st_lt <= 8'd0; st_rt <= 8'd0; st_lx <= 8'd0; st_ly <= 8'd0; st_rx <= 8'd0; st_ry <= 8'd0;
            st_blk <= 112'd0;
        end else if (report_valid) begin
            case (dev_type)
            DT_KBD: begin
                ev <= 1'b1; ev_kind <= "K"; ev_n <= 4'd8; ev_blk <= report[0 +: 112];
                st_blk <= report[0 +: 112];
                if (!k_rollover) begin
                    upd <= 1'b1; act <= k_dir; digital_act <= k_dir;
                    axis_valid <= 1'b0; axis_x <= 8'sd0; axis_y <= 8'sd0;
                    sel <= 1'b0; sta <= 1'b0; st_dir <= k_dir;
                end
            end
            DT_HID: begin
                ev <= 1'b1; ev_kind <= "P"; ev_n <= 4'd8; ev_blk <= report[0 +: 112];
                st_blk <= report[0 +: 112];
                // This decoder targets 8-byte DragonRise reports. A shorter
                // malformed packet must not translate zero-filled axes into
                // full forward/reverse throttle.
                if (rep_len >= 7'd8) begin
                upd <= 1'b1; act <= p_dir | p_btn;
                digital_act <= p_hat | p_btn;
                // Preserve partial deflection in both negative directions.
                // HID x spans -128..127, y spans -127..128.
                axis_x <= hid_x[7:0];
                axis_y <= (hid_y > 9'sd127) ? 8'sd127 : hid_y[7:0];
                axis_valid <= 1'b1;
                sel <= b6[4]; sta <= b6[5];
                st_dir <= p_dir; st_hb <= p_btn;
                end
            end
            default: begin                                     // Xbox 360
                ev <= 1'b1;
                if (x_pad) begin
                    ev_kind <= "X"; ev_n <= 4'd14; ev_blk <= xblk;
                    st_blk <= xblk;
                    upd <= 1'b1; act <= x_dir | x_face;
                    digital_act <= x_buttons;
                    axis_x <= lx[15:8]; axis_y <= ly[15:8]; axis_valid <= 1'b1;
                    sel <= xb2[5]; sta <= xb2[4];
                    st_dir <= x_dir; st_xb <= {xb3, xb2};
                    st_lt <= xblk[32 +: 8]; st_rt <= xblk[40 +: 8];
                    st_lx <= lx[15:8]; st_ly <= ly[15:8]; st_rx <= rx[15:8]; st_ry <= ry[15:8];
                end else begin                                 // status / other packet
                    ev_kind <= "W"; ev_n <= 4'd8; ev_blk <= report[0 +: 112];
                end
            end
            endcase
        end
    end
endmodule
