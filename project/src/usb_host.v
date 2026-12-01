// ============================================================================
//  usb_host.v - USB 1.1 LS/FS host for keyboards, HID gamepads, and Xbox 360
//  Target : Gowin GW5A - Verilog-2001
//
//  Three layers of state machines:
//   1. Transaction engine (X_*): TOKEN/SOF -> DATA -> HANDSHAKE, CRC5/CRC16,
//      timeout, automatic ACK of valid DATA packets; up to 64 RX bytes and 16 TX bytes.
//   2. Control transfer   (C_*): SETUP / multi-packet DATA-IN / STATUS,
//      learn bMaxPacketSize0 and read VID/PID from the Device Descriptor.
//   3. Enumeration + poll (E_*): detect attachment and SPEED (D- pull-up = LS,
//      D+ pull-up = FS) -> reset -> GET_DESCRIPTOR -> SET_ADDRESS(1) ->
//      GET_CONFIGURATION (automatic interface selection) -> SET_CONFIGURATION ->
//        * boot keyboard : SET_PROTOCOL(boot) + SET_IDLE
//        * HID gamepad   : SET_IDLE
//        * Xbox 360      : OUT commands (receiver: query gamepad status; wired: LEDs)
//      -> poll interrupt IN according to bInterval; wireless Xbox 360: when the
//      gamepad connects, send the command to light ring position "1".
//
//  Scheduling: 1 ms frames. LS: keep-alive EOP at frame start. FS: SOF packet at frame start.
//  At most one transaction per frame, started only within the frame's safe window.
// ============================================================================
module usb_host #(
    parameter integer DEBOUNCE_MS = 100,
    parameter integer RESET_MS    = 20,
    parameter integer RECOVER_MS  = 20
)(
    input  wire         clk,
    input  wire         rst,
    // ---------------- PHY ----------------
    input  wire         bit_tick,
    input  wire [1:0]   line_state,
    input  wire         phy_oe,
    output reg          phy_fs,
    output reg          bus_reset,
    output reg          ka_start,
    output reg          tx_start,
    output reg  [7:0]   tx_data,
    output reg          tx_last,
    input  wire         tx_load,
    input  wire         tx_done,
    input  wire         tx_busy,
    input  wire [7:0]   rx_data,
    input  wire         rx_valid,
    input  wire         rx_active,
    input  wire         rx_eop,
    input  wire         rx_err,
    // ---------------- status ----------------
    output reg          connected,
    output reg          configured,
    output reg          dev_unsup,    // device has no supported interface
    output reg  [2:0]   dev_type,     // 0 -, 1 keyboard, 2 HID gamepad, 3 wired X360, 4 wireless X360
    output reg  [15:0]  dev_vid,
    output reg  [15:0]  dev_pid,
    output reg          pad_link,     // wireless X360: gamepad is connected to the receiver
    output reg          report_valid,
    output reg  [255:0] report,       // IN packet, byte0 at [7:0], unused bytes = 0
    output reg  [6:0]   rep_len
);
    localparam [2:0] DT_NONE = 3'd0, DT_KBD = 3'd1, DT_HID = 3'd2,
                     DT_X360 = 3'd3, DT_X360W = 3'd4;

    localparam [7:0] PID_OUT   = 8'hE1, PID_IN    = 8'h69, PID_SETUP = 8'h2D,
                     PID_SOF   = 8'hA5,
                     PID_DATA0 = 8'hC3, PID_DATA1 = 8'h4B,
                     PID_ACK   = 8'hD2, PID_NAK   = 8'h5A, PID_STALL = 8'h1E;

    localparam [1:0] TT_SETUP = 2'd0, TT_IN = 2'd1, TT_OUT = 2'd2;
    localparam [2:0] R_ACK = 3'd0, R_NAK = 3'd1, R_STALL = 3'd2,
                     R_DATA = 3'd3, R_TMO = 3'd4, R_ERR = 3'd5;

    // ------------------------------------------------------------------
    //  CRC (reflected, LSB first)
    // ------------------------------------------------------------------
    function [4:0] crc5;
        input [10:0] d;
        integer i;
        reg [4:0] c;
        begin
            c = 5'h1F;
            for (i = 0; i < 11; i = i + 1)
                c = (c[0] ^ d[i]) ? ((c >> 1) ^ 5'h14) : (c >> 1);
            crc5 = ~c;
        end
    endfunction

    function [15:0] crc16_upd;
        input [15:0] c_in;
        input [7:0]  d;
        integer i;
        reg [15:0] c;
        begin
            c = c_in;
            for (i = 0; i < 8; i = i + 1)
                c = (c[0] ^ d[i]) ? ((c >> 1) ^ 16'hA001) : (c >> 1);
            crc16_upd = c;
        end
    endfunction

    // ------------------------------------------------------------------
    //  1 ms frames
    // ------------------------------------------------------------------
    reg [13:0] fcnt;
    reg        frame_start;
    reg [10:0] frame_no;
    reg        ka_en, frame_used, x_go, sof_pend;
    reg [3:0]  x_state;
    wire [13:0] flast = phy_fs ? 14'd11999 : 14'd1499;
    wire [13:0] w_lo  = phy_fs ? 14'd80    : 14'd16;
    wire [13:0] w_hi  = phy_fs ? 14'd10000 : 14'd900;

    always @(posedge clk) begin
        frame_start <= 1'b0;
        if (rst) begin
            fcnt <= 14'd0; frame_no <= 11'd0;
        end else if (bit_tick) begin
            if (fcnt >= flast) begin
                fcnt <= 14'd0; frame_start <= 1'b1; frame_no <= frame_no + 11'd1;
            end else
                fcnt <= fcnt + 14'd1;
        end
    end

    always @(posedge clk) begin
        if (rst) ka_start <= 1'b0;
        else     ka_start <= frame_start & ka_en & ~phy_fs & ~tx_busy & ~bus_reset;
    end

    always @(posedge clk) begin
        if (rst || frame_start) frame_used <= 1'b0;
        else if (x_go)          frame_used <= 1'b1;
    end

    wire slot_ok = ka_en && !frame_used && !tx_busy && !x_go && !sof_pend &&
                   (x_state == 4'd0) && (fcnt >= w_lo) && (fcnt < w_hi);

    // ==================================================================
    //  1. TRANSACTION ENGINE
    // ==================================================================
    localparam [3:0] X_IDLE = 4'd0, X_TOKW = 4'd1, X_GAP  = 4'd2, X_DATW = 4'd3,
                     X_RX   = 4'd4, X_EVAL = 4'd5, X_AGAP = 4'd6, X_ACKW = 4'd7,
                     X_FIN  = 4'd8, X_SOFW = 4'd9;
    localparam [1:0] M_TOKEN = 2'd0, M_DATA = 2'd1, M_HS = 2'd2;

    reg  [1:0]  x_type;
    reg  [6:0]  x_addr;
    reg  [3:0]  x_ep;
    reg  [7:0]  x_dpid;
    reg  [4:0]  x_dlen;       // 0..16 transmit data bytes
    reg         x_sof;
    reg         x_done;
    reg  [2:0]  x_res;
    reg         x_rxtog;
    reg  [6:0]  x_rxlen;      // 0..64 receive data bytes
    reg  [7:0]  txbuf [0:15];

    reg  [1:0]  tx_mode;
    reg  [4:0]  tidx;
    reg  [15:0] crc_tx;
    reg  [5:0]  tcnt;

    reg  [7:0]  rpid;
    reg  [6:0]  rcnt;
    reg  [15:0] crc_rx;
    reg  [7:0]  rbuf [0:63];

    wire [10:0] tok11  = x_sof ? frame_no : {x_ep, x_addr};
    wire [15:0] tok16  = {crc5(tok11), tok11};
    wire [7:0]  tokpid = x_sof ? PID_SOF :
                         (x_type == TT_SETUP) ? PID_SETUP :
                         (x_type == TT_IN)    ? PID_IN    : PID_OUT;
    wire [4:0]  tim1   = tidx - 5'd1;

    always @* begin
        tx_data = 8'h00;
        tx_last = 1'b0;
        case (tx_mode)
        M_TOKEN: case (tidx)
                    5'd0:    tx_data = tokpid;
                    5'd1:    tx_data = tok16[7:0];
                    default: begin tx_data = tok16[15:8]; tx_last = 1'b1; end
                 endcase
        M_DATA:  if (tidx == 5'd0)                 tx_data = x_dpid;
                 else if (tidx <= x_dlen)          tx_data = txbuf[tim1[3:0]];
                 else if (tidx == x_dlen + 5'd1)   tx_data = ~crc_tx[7:0];
                 else begin                        tx_data = ~crc_tx[15:8]; tx_last = 1'b1; end
        default: begin tx_data = PID_ACK; tx_last = 1'b1; end
        endcase
    end

    wire rpid_ok = (rpid[3:0] == ~rpid[7:4]);
    wire [5:0] rwi = rcnt[5:0] - 6'd1;

    always @(posedge clk) begin
        tx_start <= 1'b0;
        x_done   <= 1'b0;
        if (rst) begin
            x_state <= X_IDLE; tx_mode <= M_TOKEN; tidx <= 5'd0;
            sof_pend <= 1'b0; x_sof <= 1'b0;
        end else begin
            if (frame_start && ka_en && phy_fs) sof_pend <= 1'b1;
            if (tx_load) begin
                tidx <= tidx + 5'd1;
                if (tx_mode == M_DATA && tidx != 5'd0 && tidx <= x_dlen)
                    crc_tx <= crc16_upd(crc_tx, tx_data);
            end

            case (x_state)
            X_IDLE: if (sof_pend && !tx_busy) begin              // SOF (Full-Speed)
                sof_pend <= 1'b0; x_sof <= 1'b1;
                tx_mode <= M_TOKEN; tidx <= 5'd0; tx_start <= 1'b1;
                x_state <= X_SOFW;
            end else if (x_go) begin
                x_sof <= 1'b0;
                tx_mode <= M_TOKEN; tidx <= 5'd0; tx_start <= 1'b1;
                x_state <= X_TOKW;
            end
            X_SOFW: if (tx_done) begin x_sof <= 1'b0; x_state <= X_IDLE; end
            X_TOKW: if (tx_done) begin
                tcnt <= 6'd0; rcnt <= 7'd0; crc_rx <= 16'hFFFF;
                x_state <= (x_type == TT_IN) ? X_RX : X_GAP;
            end
            X_GAP: begin
                if (bit_tick) tcnt <= tcnt + 6'd1;
                if (tcnt == 6'd2) begin
                    tx_mode <= M_DATA; tidx <= 5'd0; crc_tx <= 16'hFFFF;
                    tx_start <= 1'b1; x_state <= X_DATW;
                end
            end
            X_DATW: if (tx_done) begin
                tcnt <= 6'd0; rcnt <= 7'd0; crc_rx <= 16'hFFFF; x_state <= X_RX;
            end
            X_RX: begin
                if (rx_valid) begin
                    if (rcnt == 7'd0) rpid <= rx_data;
                    else begin
                        crc_rx <= crc16_upd(crc_rx, rx_data);
                        if (rcnt <= 7'd64) rbuf[rwi] <= rx_data;
                    end
                    if (rcnt != 7'd127) rcnt <= rcnt + 7'd1;
                end
                if (rx_err) begin
                    x_res <= R_ERR; x_state <= X_FIN;
                end else if (rx_eop) begin
                    x_state <= X_EVAL;
                end else if (!rx_active) begin
                    if (bit_tick) tcnt <= tcnt + 6'd1;
                    if (tcnt >= 6'd32) begin x_res <= R_TMO; x_state <= X_FIN; end
                end
            end
            X_EVAL: begin
                x_state <= X_FIN;
                x_res   <= R_ERR;
                if (rpid_ok) begin
                    case (rpid)
                    PID_ACK:   x_res <= R_ACK;
                    PID_NAK:   x_res <= R_NAK;
                    PID_STALL: x_res <= R_STALL;
                    PID_DATA0, PID_DATA1:
                        if (x_type == TT_IN && rcnt >= 7'd3 && rcnt <= 7'd67 &&
                            crc_rx == 16'hB001) begin
                            x_res   <= R_DATA;
                            x_rxtog <= (rpid == PID_DATA1);
                            x_rxlen <= rcnt - 7'd3;
                            tcnt    <= 6'd0;
                            x_state <= X_AGAP;
                        end
                    default: x_res <= R_ERR;
                    endcase
                end
            end
            X_AGAP: begin
                if (bit_tick) tcnt <= tcnt + 6'd1;
                if (tcnt == 6'd6) begin
                    tx_mode <= M_HS; tidx <= 5'd0; tx_start <= 1'b1; x_state <= X_ACKW;
                end
            end
            X_ACKW: if (tx_done) x_state <= X_FIN;
            X_FIN:  begin x_done <= 1'b1; x_state <= X_IDLE; end
            default: x_state <= X_IDLE;
            endcase
        end
    end

    // ==================================================================
    //  Configuration Descriptor parser - interface selection
    //   priority: boot keyboard > Xbox 360 (FF/5D/01 wired, FF/5D/81 wireless)
    //             > any HID with an interrupt IN endpoint
    // ==================================================================
    reg  [7:0] d_pos, d_len, d_type;
    reg  [7:0] cur_if, cur_cls, cur_sub, ep_tmp, ep_att;
    reg        is_hid, is_kbd, x_cand, p_stop;
    reg        found_kbd, found_gen, found_x, x_wl, x_has_out;
    reg  [3:0] kep, gep, xep, xoep;
    reg  [7:0] kif, gif, xif, kint, gint, xint;
    reg  [7:0] cfg_val;
    reg        p_reset, p_en;
    reg  [7:0] p_byte;
    wire [7:0] nlen = (d_pos == 8'd0) ? p_byte : d_len;

    always @(posedge clk) begin
        if (rst || p_reset) begin
            d_pos <= 8'd0; d_len <= 8'd0; d_type <= 8'd0; p_stop <= 1'b0;
            is_hid <= 1'b0; is_kbd <= 1'b0; x_cand <= 1'b0;
            found_kbd <= 1'b0; found_gen <= 1'b0; found_x <= 1'b0;
            x_wl <= 1'b0; x_has_out <= 1'b0;
            kep <= 4'd1; gep <= 4'd1; xep <= 4'd1; xoep <= 4'd1;
            kif <= 8'd0; gif <= 8'd0; xif <= 8'd0;
            kint <= 8'd10; gint <= 8'd10; xint <= 8'd4; cfg_val <= 8'd1;
        end else if (p_en && !p_stop) begin
            if (d_pos == 8'd0) begin
                d_len <= p_byte;
                if (p_byte < 8'd2) p_stop <= 1'b1;
            end else if (d_pos == 8'd1) begin
                d_type <= p_byte;
                if (p_byte == 8'd4) begin
                    is_hid <= 1'b0; is_kbd <= 1'b0;
                    if (found_x) x_cand <= 1'b0;          // accept only the first Xbox interface
                end
            end else begin
                case (d_type)
                8'd2: if (d_pos == 8'd5) cfg_val <= p_byte;
                8'd4: case (d_pos)
                        8'd2: cur_if  <= p_byte;
                        8'd5: begin cur_cls <= p_byte; is_hid <= (p_byte == 8'd3); end
                        8'd6: cur_sub <= p_byte;
                        8'd7: begin
                            is_kbd <= (cur_cls == 8'd3) && (cur_sub == 8'd1) && (p_byte == 8'd1);
                            if (!found_x && cur_cls == 8'hFF && cur_sub == 8'h5D &&
                                (p_byte == 8'h01 || p_byte == 8'h81)) begin
                                x_cand <= 1'b1; xif <= cur_if; x_wl <= (p_byte == 8'h81);
                            end
                        end
                        default: ;
                      endcase
                8'd5: begin
                        if (d_pos == 8'd2) ep_tmp <= p_byte;
                        if (d_pos == 8'd3) ep_att <= p_byte;
                        if (d_pos == 8'd6 && ep_att[1:0] == 2'b11) begin   // interrupt
                            if (ep_tmp[7]) begin                             // IN
                                if (is_kbd && !found_kbd) begin
                                    found_kbd <= 1'b1; kep <= ep_tmp[3:0]; kif <= cur_if; kint <= p_byte;
                                end
                                if (is_hid && !found_gen) begin
                                    found_gen <= 1'b1; gep <= ep_tmp[3:0]; gif <= cur_if; gint <= p_byte;
                                end
                                if (x_cand && !found_x) begin
                                    found_x <= 1'b1; xep <= ep_tmp[3:0]; xint <= p_byte;
                                end
                            end else if (x_cand && !x_has_out) begin         // OUT
                                x_has_out <= 1'b1; xoep <= ep_tmp[3:0];
                            end
                        end
                      end
                default: ;
                endcase
            end
            d_pos <= (d_pos + 8'd1 >= nlen) ? 8'd0 : d_pos + 8'd1;
        end
    end

    wire [2:0] sel_type = found_kbd ? DT_KBD :
                          found_x   ? (x_wl ? DT_X360W : DT_X360) :
                          found_gen ? DT_HID : DT_NONE;
    wire [3:0] sel_ep   = found_kbd ? kep  : found_x ? xep  : gep;
    wire [7:0] sel_if   = found_kbd ? kif  : found_x ? xif  : gif;
    wire [7:0] sel_int  = found_kbd ? kint : found_x ? xint : gint;

    // ==================================================================
    //  2. CONTROL TRANSFER + 3. ENUMERATION / POLL
    // ==================================================================
    localparam [3:0] C_IDLE = 4'd0,  C_SETUP = 4'd1, C_SETUP_W = 4'd2,
                     C_DIN  = 4'd3,  C_DIN_W = 4'd4, C_PARSE   = 4'd5,
                     C_DNXT = 4'd6,  C_SOUT  = 4'd7, C_SOUT_W  = 4'd8,
                     C_SIN  = 4'd9,  C_SIN_W = 4'd10, C_FIN    = 4'd11;

    localparam [4:0] E_DISC  = 5'd0,  E_RST    = 5'd1,  E_REC    = 5'd2,
                     E_GDEV  = 5'd3,  E_SADDR  = 5'd4,  E_WADDR  = 5'd5,
                     E_GCFG  = 5'd6,  E_SCFG   = 5'd7,  E_SPROTO = 5'd8,
                     E_SIDLE = 5'd9,  E_XINIT  = 5'd10, E_CONF   = 5'd11,
                     E_PWAIT = 5'd12, E_POLL   = 5'd13, E_POLLW  = 5'd14,
                     E_OUT   = 5'd15, E_OUTW   = 5'd16, E_CTW    = 5'd17,
                     E_UNSUP = 5'd18;

    reg [3:0]  c_state;
    reg [4:0]  e_state, e_ret;
    reg        ct_go, ct_in, ct_cfg, ct_stall_ok;
    reg [7:0]  ct_wlen;
    reg        ct_done, ct_fail, ct_stall;
    reg        c_tog;
    reg [2:0]  c_retry;
    reg [8:0]  c_total;
    reg [6:0]  c_plen;
    reg [5:0]  p_i;
    reg [7:0]  dev_mps;
    reg [7:0]  tmr;
    reg        in_tog, out_tog, out_pend;
    reg [4:0]  out_len;
    reg [3:0]  err_cnt;
    reg [7:0]  se0_cnt;
    reg [6:0]  dev_addr;
    reg [1:0]  ls_e;
    reg [7:0]  poll_int;
    wire [8:0] p_off = c_total + p_i;
    integer    k;

    always @(posedge clk) ls_e <= line_state;

    // device removal: prolonged SE0 while the host is not driving the bus
    always @(posedge clk) begin
        if (rst || phy_oe || line_state != 2'b00) se0_cnt <= 8'd0;
        else if (bit_tick && se0_cnt != 8'hFF)    se0_cnt <= se0_cnt + 8'd1;
    end
    wire unplugged = (se0_cnt > 8'd100);

    // ---------------- Control transfer FSM (+ issue poll/OUT commands) ----------------
    always @(posedge clk) begin
        x_go    <= 1'b0;
        ct_done <= 1'b0;
        p_en    <= 1'b0;
        if (rst || e_state == E_DISC) begin
            c_state <= C_IDLE;
            dev_mps <= 8'd8;
        end else begin
            case (c_state)
            C_IDLE: if (ct_go) begin
                c_retry <= 3'd0; c_total <= 9'd0; ct_fail <= 1'b0; ct_stall <= 1'b0;
                c_state <= C_SETUP;
            end
            C_SETUP: if (slot_ok) begin
                x_go <= 1'b1; x_type <= TT_SETUP; x_addr <= dev_addr; x_ep <= 4'd0;
                x_dpid <= PID_DATA0; x_dlen <= 5'd8; c_state <= C_SETUP_W;
            end
            C_SETUP_W: if (x_done) begin
                if (x_res == R_ACK) begin
                    c_tog <= 1'b1; c_retry <= 3'd0; c_state <= ct_in ? C_DIN : C_SIN;
                end else if (x_res == R_STALL) begin
                    ct_stall <= 1'b1; c_state <= C_FIN;
                end else if (c_retry == 3'd7) begin
                    ct_fail <= 1'b1; c_state <= C_FIN;
                end else begin
                    c_retry <= c_retry + 3'd1; c_state <= C_SETUP;
                end
            end
            C_DIN: if (slot_ok) begin
                x_go <= 1'b1; x_type <= TT_IN; x_addr <= dev_addr; x_ep <= 4'd0;
                c_state <= C_DIN_W;
            end
            C_DIN_W: if (x_done) begin
                case (x_res)
                R_DATA: begin
                    c_retry <= 3'd0;
                    if (x_rxtog == c_tog) begin
                        c_tog <= ~c_tog; c_plen <= x_rxlen; p_i <= 6'd0;
                        c_state <= (x_rxlen != 7'd0) ? C_PARSE : C_DNXT;
                    end else
                        c_state <= C_DIN;
                end
                R_NAK:   c_state <= C_DIN;
                R_STALL: begin ct_stall <= 1'b1; c_state <= C_FIN; end
                default: if (c_retry == 3'd7) begin ct_fail <= 1'b1; c_state <= C_FIN; end
                         else begin c_retry <= c_retry + 3'd1; c_state <= C_DIN; end
                endcase
            end
            C_PARSE: begin
                if (ct_cfg) begin
                    p_en <= 1'b1; p_byte <= rbuf[p_i];
                end else case (p_off)                       // Device Descriptor
                    9'd7:  dev_mps       <= rbuf[p_i];
                    9'd8:  dev_vid[7:0]  <= rbuf[p_i];
                    9'd9:  dev_vid[15:8] <= rbuf[p_i];
                    9'd10: dev_pid[7:0]  <= rbuf[p_i];
                    9'd11: dev_pid[15:8] <= rbuf[p_i];
                    default: ;
                endcase
                p_i <= p_i + 6'd1;
                if ({1'b0, p_i} + 7'd1 == c_plen) c_state <= C_DNXT;
            end
            C_DNXT: begin
                c_total <= c_total + c_plen;
                if ({1'b0, c_plen} < dev_mps || (c_total + c_plen) >= {1'b0, ct_wlen})
                    c_state <= C_SOUT;
                else
                    c_state <= C_DIN;
            end
            C_SOUT: if (slot_ok) begin
                x_go <= 1'b1; x_type <= TT_OUT; x_addr <= dev_addr; x_ep <= 4'd0;
                x_dpid <= PID_DATA1; x_dlen <= 5'd0; c_state <= C_SOUT_W;
            end
            C_SOUT_W: if (x_done) begin
                case (x_res)
                R_ACK:   c_state <= C_FIN;
                R_NAK:   c_state <= C_SOUT;
                R_STALL: begin ct_stall <= 1'b1; c_state <= C_FIN; end
                default: if (c_retry == 3'd7) begin ct_fail <= 1'b1; c_state <= C_FIN; end
                         else begin c_retry <= c_retry + 3'd1; c_state <= C_SOUT; end
                endcase
            end
            C_SIN: if (slot_ok) begin
                x_go <= 1'b1; x_type <= TT_IN; x_addr <= dev_addr; x_ep <= 4'd0;
                c_state <= C_SIN_W;
            end
            C_SIN_W: if (x_done) begin
                case (x_res)
                R_DATA:  c_state <= C_FIN;
                R_NAK:   c_state <= C_SIN;
                R_STALL: begin ct_stall <= 1'b1; c_state <= C_FIN; end
                default: if (c_retry == 3'd7) begin ct_fail <= 1'b1; c_state <= C_FIN; end
                         else begin c_retry <= c_retry + 3'd1; c_state <= C_SIN; end
                endcase
            end
            C_FIN: begin ct_done <= 1'b1; c_state <= C_IDLE; end
            default: c_state <= C_IDLE;
            endcase

            // ---- polling transactions: OUT (commands) takes priority over IN ----
            if (c_state == C_IDLE && !ct_go && slot_ok) begin
                if (e_state == E_OUT) begin
                    x_go <= 1'b1; x_type <= TT_OUT; x_addr <= dev_addr; x_ep <= xoep;
                    x_dpid <= out_tog ? PID_DATA1 : PID_DATA0; x_dlen <= out_len;
                end else if (e_state == E_POLL) begin
                    x_go <= 1'b1; x_type <= TT_IN; x_addr <= dev_addr; x_ep <= sel_ep;
                end
            end
        end
    end

    // ---------------- Enumeration FSM ----------------
    task start_ct;
        input [63:0] pkt;
        input        din;
        input [7:0]  wlen;
        input        cfg;
        input        stall_ok;
        input [4:0]  ret;
        begin
            {txbuf[7], txbuf[6], txbuf[5], txbuf[4],
             txbuf[3], txbuf[2], txbuf[1], txbuf[0]} <= pkt;
            ct_in <= din; ct_wlen <= wlen; ct_cfg <= cfg; ct_stall_ok <= stall_ok;
            ct_go <= 1'b1; e_ret <= ret; e_state <= E_CTW;
        end
    endtask

    // load a 12-byte OUT command (wireless receiver) / 3-byte command (wired gamepad)
    task load_out;
        input [95:0] pkt;      // byte0 at [7:0]
        input [4:0]  len;
        begin
            {txbuf[11], txbuf[10], txbuf[9], txbuf[8], txbuf[7], txbuf[6],
             txbuf[5],  txbuf[4],  txbuf[3], txbuf[2], txbuf[1], txbuf[0]} <= pkt;
            out_len <= len; out_pend <= x_has_out;
        end
    endtask
    localparam [95:0] W_INQUIRY = 96'h0000_0000_0000_0000_C00F_0008; // 08 00 0F C0 00..
    localparam [95:0] W_LED1    = 96'h0000_0000_0000_0000_4208_0000; // 00 00 08 42: LED "1"
    localparam [95:0] C_LED1    = 96'h0000_0000_0000_0000_0002_0301; // 01 03 02  : LED "1"

    always @(posedge clk) begin
        ct_go        <= 1'b0;
        p_reset      <= 1'b0;
        report_valid <= 1'b0;
        if (rst) begin
            e_state <= E_DISC; tmr <= 8'd0; bus_reset <= 1'b0; ka_en <= 1'b0;
            connected <= 1'b0; configured <= 1'b0; dev_unsup <= 1'b0;
            dev_type <= DT_NONE; dev_addr <= 7'd0; pad_link <= 1'b0; phy_fs <= 1'b0;
            report <= 256'd0; rep_len <= 7'd0; out_pend <= 1'b0;
        end else begin
            if (frame_start && tmr != 8'hFF) tmr <= tmr + 8'd1;

            if (e_state != E_DISC && e_state != E_RST && unplugged) begin
                e_state <= E_DISC; tmr <= 8'd0;
            end else case (e_state)
            E_DISC: begin
                ka_en <= 1'b0; bus_reset <= 1'b0; connected <= 1'b0; configured <= 1'b0;
                dev_unsup <= 1'b0; dev_type <= DT_NONE; dev_addr <= 7'd0;
                pad_link <= 1'b0; out_pend <= 1'b0;
                if (line_state != ls_e)
                    tmr <= 8'd0;
                else if (line_state == 2'b01 || line_state == 2'b10) begin
                    if (tmr >= DEBOUNCE_MS) begin
                        phy_fs    <= (line_state == 2'b10);   // D+ pull-up = Full-Speed
                        connected <= 1'b1;
                        bus_reset <= 1'b1;
                        tmr       <= 8'd0;
                        e_state   <= E_RST;
                    end
                end else
                    tmr <= 8'd0;
            end
            E_RST: if (tmr >= RESET_MS) begin
                bus_reset <= 1'b0; ka_en <= 1'b1; tmr <= 8'd0; e_state <= E_REC;
            end
            E_REC: if (tmr >= RECOVER_MS) e_state <= E_GDEV;

            E_GDEV:  start_ct(64'h0012_0000_0100_0680, 1'b1, 8'd18, 1'b0, 1'b0, E_SADDR);
            E_SADDR: start_ct(64'h0000_0000_0001_0500, 1'b0, 8'd0,  1'b0, 1'b0, E_WADDR);
            E_WADDR: begin dev_addr <= 7'd1; tmr <= 8'd0; e_state <= E_GCFG; end
            E_GCFG: if (tmr >= 8'd3) begin
                p_reset <= 1'b1;
                start_ct(64'h00FF_0000_0200_0680, 1'b1, 8'd255, 1'b1, 1'b0, E_SCFG);
            end
            E_SCFG: begin
                dev_type <= sel_type;
                poll_int <= (sel_int == 8'd0) ? 8'd1 : sel_int;
                if (sel_type == DT_NONE) begin
                    dev_unsup <= 1'b1; e_state <= E_UNSUP;
                end else
                    start_ct({40'h0000_0000_00, cfg_val, 16'h0900}, 1'b0, 8'd0, 1'b0, 1'b0, E_SPROTO);
            end
            E_SPROTO:
                if (dev_type == DT_KBD)
                    start_ct({24'h0000_00, sel_if, 32'h0000_0B21}, 1'b0, 8'd0, 1'b0, 1'b1, E_SIDLE);
                else if (dev_type == DT_HID)
                    e_state <= E_SIDLE;
                else
                    e_state <= E_XINIT;
            E_SIDLE:  start_ct({24'h0000_00, sel_if, 32'h0000_0A21}, 1'b0, 8'd0, 1'b0, 1'b1, E_CONF);
            E_XINIT: begin
                if (dev_type == DT_X360W) load_out(W_INQUIRY, 5'd12);
                else                      begin load_out(C_LED1, 5'd3); pad_link <= 1'b1; end
                e_state <= E_CONF;
            end
            E_CONF: begin
                configured <= 1'b1; in_tog <= 1'b0; out_tog <= 1'b0; err_cnt <= 4'd0;
                tmr <= 8'd0; e_state <= E_PWAIT;
            end

            E_CTW: if (ct_done) begin
                if (ct_fail || (ct_stall && !ct_stall_ok)) begin
                    e_state <= E_DISC; tmr <= 8'd0;
                end else
                    e_state <= e_ret;
            end

            E_PWAIT: if (out_pend)              e_state <= E_OUT;
                     else if (tmr >= poll_int)  e_state <= E_POLL;
            E_OUT:   if (x_go) e_state <= E_OUTW;
            E_OUTW:  if (x_done) begin
                e_state <= E_PWAIT;
                case (x_res)
                R_ACK:   begin out_tog <= ~out_tog; out_pend <= 1'b0; err_cnt <= 4'd0; end
                R_NAK:   ;                                  // retry in the next frame
                R_STALL: out_pend <= 1'b0;                  // device rejected the command: discard it
                default: if (err_cnt == 4'd15) e_state <= E_DISC;
                         else err_cnt <= err_cnt + 4'd1;
                endcase
            end
            E_POLL:  if (x_go) e_state <= E_POLLW;
            E_POLLW: if (x_done) begin
                tmr <= 8'd0; e_state <= E_PWAIT;
                case (x_res)
                R_DATA: begin
                    err_cnt <= 4'd0;
                    if (x_rxtog == in_tog) begin
                        in_tog <= ~in_tog;
                        if (x_rxlen >= ((dev_type == DT_KBD || dev_type == DT_HID) ? 7'd3 : 7'd1)) begin
                            for (k = 0; k < 32; k = k + 1)
                                report[8*k +: 8] <= (k < x_rxlen) ? rbuf[k] : 8'h00;
                            rep_len      <= x_rxlen;
                            report_valid <= 1'b1;
                        end
                        // wireless Xbox 360: gamepad connection status
                        if (dev_type == DT_X360W && x_rxlen >= 7'd2) begin
                            if (rbuf[0][3]) begin                       // status packet 08 xx
                                pad_link <= rbuf[1][7];
                                if (rbuf[1][7] && !pad_link) load_out(W_LED1, 5'd12);
                            end else if (rbuf[1] == 8'h01 && !pad_link) begin
                                pad_link <= 1'b1;                       // data received = connected
                                load_out(W_LED1, 5'd12);
                            end
                        end
                    end
                end
                R_NAK:   err_cnt <= 4'd0;
                default: if (err_cnt == 4'd15) e_state <= E_DISC;
                         else err_cnt <= err_cnt + 4'd1;
                endcase
            end
            E_UNSUP: ;                                       // wait for device removal
            default: e_state <= E_DISC;
            endcase
        end
    end
endmodule
