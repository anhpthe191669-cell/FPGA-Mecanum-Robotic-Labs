// ============================================================================
//  usb_phy.v - Dual-speed USB 1.1 PHY: Low-Speed 1.5 Mb/s / Full-Speed 12 Mb/s
//  Target : Gowin GW5A - Verilog-2001
//
//  * CLK_HZ must be a multiple of 12 MHz (60 MHz recommended: FS = 5 clk/bit,
//    LS = 40 clk/bit -> jitter-free transmission).
//  * Select the speed at runtime with 'fs' (the host detects it on attachment).
//  * TX : SYNC + NRZI + bit-stuffing + EOP, keep-alive LS, bus reset
//  * RX : recover phase at each edge, sample at mid-bit, detect SYNC, decode NRZI, unstuff
//
//  Line states:          Low-Speed            Full-Speed
//     J (idle)           D+=0 D-=1            D+=1 D-=0
//     K                  D+=1 D-=0            D+=0 D-=1
//     SE0                D+=0 D-=0            D+=0 D-=0
// ============================================================================
module usb_phy #(
    parameter integer CLK_HZ = 60_000_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       fs,          // 1 = Full-Speed, 0 = Low-Speed
    // ---- USB pins ----
    input  wire       dp_i,
    input  wire       dm_i,
    output reg        dp_o,
    output reg        dm_o,
    output reg        oe,
    // ---- transmit ----
    input  wire       bus_reset,   // =1: force SE0 (USB bus reset)
    input  wire       ka_start,    // pulse: Low-Speed keep-alive (EOP)
    input  wire       tx_start,    // pulse: start packet (SYNC + bytes)
    input  wire [7:0] tx_data,
    input  wire       tx_last,
    output reg        tx_load,
    output reg        tx_done,
    output wire       tx_busy,
    // ---- receive ----
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        rx_active,
    output reg        rx_eop,
    output reg        rx_err,
    // ---- status ----
    output wire [1:0] line_state,  // synchronized {D+, D-} (raw line levels)
    output reg        bit_tick     // one pulse per bit at the current speed
);
    localparam integer DIV_LS = CLK_HZ / 1_500_000;   // 40 @ 60 MHz
    localparam integer DIV_FS = CLK_HZ / 12_000_000;  //  5 @ 60 MHz

    wire [7:0] div_m1 = fs ? (DIV_FS - 1) : (DIV_LS - 1);
    wire [7:0] half_m1 = fs ? (DIV_FS / 2 - 1) : (DIV_LS / 2 - 1);
    wire [1:0] LJ = fs ? 2'b10 : 2'b01;
    wire [1:0] LK = fs ? 2'b01 : 2'b10;

    // ---------------- input pin synchronization ----------------
    reg [1:0] dp_s, dm_s;
    reg [1:0] ls_d;
    wire [1:0] ls = {dp_s[1], dm_s[1]};
    assign line_state = ls;
    always @(posedge clk) begin
        dp_s <= {dp_s[0], dp_i};
        dm_s <= {dm_s[0], dm_i};
        ls_d <= ls;
    end
    wire ls_change = (ls != ls_d);

    // ---------------- transmit bit timing ----------------
    reg [7:0] tcnt;
    always @(posedge clk) begin
        if (rst) begin
            tcnt <= 8'd0; bit_tick <= 1'b0;
        end else begin
            bit_tick <= (tcnt == div_m1);
            tcnt     <= (tcnt >= div_m1) ? 8'd0 : tcnt + 8'd1;
        end
    end

    // ================================================================
    //  TRANSMITTER
    // ================================================================
    localparam [2:0] T_IDLE = 3'd0, T_BITS = 3'd1, T_TAIL = 3'd2,
                     T_EOP2 = 3'd3, T_EOPJ = 3'd4, T_REL  = 3'd5, T_RST = 3'd6;
    reg [2:0] tst;
    reg [7:0] tsh;
    reg [2:0] tbit;
    reg [2:0] tones;
    reg       tlvl;        // 1 = K, 0 = J
    reg       tmore;
    assign tx_busy = (tst != T_IDLE);

    task drive_lvl; input lv; begin dp_o <= lv ^ fs; dm_o <= ~lv ^ fs; end endtask
    task drive_se0;           begin dp_o <= 1'b0;    dm_o <= 1'b0;    end endtask

    always @(posedge clk) begin
        tx_load <= 1'b0;
        tx_done <= 1'b0;
        if (rst) begin
            tst <= T_IDLE; oe <= 1'b0; dp_o <= 1'b0; dm_o <= 1'b0; tlvl <= 1'b0;
        end else if (bus_reset) begin
            tst <= T_RST; oe <= 1'b1; drive_se0;
        end else begin
            case (tst)
            T_RST:  begin oe <= 1'b0; tst <= T_IDLE; end
            T_IDLE: begin
                if (tx_start) begin
                    oe <= 1'b1; tlvl <= 1'b0; drive_lvl(1'b0);
                    tsh <= 8'h80;                 // SYNC = KJKJKJKK
                    tbit <= 3'd0; tones <= 3'd0; tmore <= 1'b1;
                    tst <= T_BITS;
                end else if (ka_start) begin
                    oe <= 1'b1; drive_lvl(1'b0); tones <= 3'd0;
                    tst <= T_TAIL;
                end
            end
            T_BITS: if (bit_tick) begin
                if (tones == 3'd6) begin          // insert a stuffed bit
                    tlvl <= ~tlvl; drive_lvl(~tlvl); tones <= 3'd0;
                end else begin
                    if (tsh[0]) begin drive_lvl(tlvl); tones <= tones + 3'd1; end
                    else begin tlvl <= ~tlvl; drive_lvl(~tlvl); tones <= 3'd0; end
                    if (tbit == 3'd7) begin
                        tbit <= 3'd0;
                        if (tmore) begin
                            tsh <= tx_data; tmore <= ~tx_last; tx_load <= 1'b1;
                        end else
                            tst <= T_TAIL;
                    end else begin
                        tsh <= {1'b0, tsh[7:1]}; tbit <= tbit + 3'd1;
                    end
                end
            end
            T_TAIL: if (bit_tick) begin
                if (tones == 3'd6) begin
                    tlvl <= ~tlvl; drive_lvl(~tlvl); tones <= 3'd0;
                end else begin
                    drive_se0; tst <= T_EOP2;
                end
            end
            T_EOP2: if (bit_tick) begin drive_se0;       tst <= T_EOPJ; end
            T_EOPJ: if (bit_tick) begin drive_lvl(1'b0); tst <= T_REL;  end
            T_REL : if (bit_tick) begin oe <= 1'b0; tx_done <= 1'b1; tst <= T_IDLE; end
            default: tst <= T_IDLE;
            endcase
        end
    end

    // ================================================================
    //  RECEIVER
    // ================================================================
    reg [7:0] rcnt;
    wire      rx_samp = (rcnt == 8'd0) && !ls_change;
    always @(posedge clk) begin
        if (rst)            rcnt <= 8'd0;
        else if (ls_change) rcnt <= half_m1;      // edge: sample after approximately half a bit
        else if (rcnt == 0) rcnt <= div_m1;       // then sample once per bit
        else                rcnt <= rcnt - 8'd1;
    end

    localparam [1:0] R_IDLE = 2'd0, R_SYNC = 2'd1, R_DATA = 2'd2, R_WAIT = 2'd3;
    reg [1:0] rxs;
    reg [1:0] rprev;
    reg [2:0] rzeros, rones, rbit;
    reg [7:0] rsh;
    wire      rb = (ls == rprev);                // NRZI: unchanged level = '1'

    always @(posedge clk) begin
        rx_valid <= 1'b0;
        rx_eop   <= 1'b0;
        rx_err   <= 1'b0;
        if (rst || oe) begin
            rxs <= R_IDLE; rx_active <= 1'b0;
        end else begin
            case (rxs)
            R_IDLE: if (ls == LK) begin
                rprev <= LJ; rzeros <= 3'd0; rxs <= R_SYNC;
            end
            R_SYNC: if (rx_samp) begin
                if (ls == 2'b00 || ls == 2'b11) rxs <= R_WAIT;
                else begin
                    rprev <= ls;
                    if (!rb) begin
                        if (rzeros != 3'd7) rzeros <= rzeros + 3'd1;
                    end else if (rzeros >= 3'd3) begin   // ...KK: end of SYNC
                        rones <= 3'd1; rbit <= 3'd0; rx_active <= 1'b1; rxs <= R_DATA;
                    end else
                        rzeros <= 3'd0;
                end
            end
            R_DATA: if (rx_samp) begin
                if (ls == 2'b00) begin
                    rx_eop <= 1'b1; rx_active <= 1'b0; rxs <= R_WAIT;
                end else begin
                    rprev <= ls;
                    if (rones == 3'd6) begin
                        if (rb) begin rx_err <= 1'b1; rx_active <= 1'b0; rxs <= R_WAIT; end
                        rones <= 3'd0;
                    end else begin
                        rones <= rb ? rones + 3'd1 : 3'd0;
                        rsh   <= {rb, rsh[7:1]};
                        rbit  <= rbit + 3'd1;
                        if (rbit == 3'd7) begin
                            rx_data <= {rb, rsh[7:1]}; rx_valid <= 1'b1;
                        end
                    end
                end
            end
            R_WAIT: if (rx_samp && ls == LJ) rxs <= R_IDLE;
            endcase
        end
    end
endmodule
