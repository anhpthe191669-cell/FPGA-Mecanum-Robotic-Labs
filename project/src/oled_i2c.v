// ============================================================================
//  oled_i2c.v - Display USB HID status on an I2C OLED (SSD1306 / SH1106)
//
//  ACG525 I2C bus (shared by OLED + RTC + EEPROM): SCL = R3, SDA = T3
//  - Automatically probe the OLED address: try 0x3C, then 0x3D on NACK (alternating).
//  - Write in page-addressing mode (B0+page, low column, high column), supporting
//    both SSD1306 and SH1106 (set COL_OFFSET = 2 for SH1106).
//  - Continuously refresh the entire display (approximately 40 frames/s at 400 kHz).
//
//  Content (5x7 font, 16 characters x 8 lines; 128x32 OLED shows lines 1..4)
//   Xbox 360:                     HID gamepad / keyboard:
//    0 USB FS > OLED               USB LS > OLED
//    1 X360W 045E:0719             PAD  0079:0006
//    2 STK L7F80 R0000             B0-3 7F 7F 7F 7F
//    3 TRG L00 RFF GLR             B4-7 7F 0F 00 00
//    4 D:^v<> YAXB []ST            D:^v<> B:1234 ST   /  KEY 52 00 00
//    5 LED #*.. N:002A             LED #*.. N:002A
//    6 PAD1 LINKED                 ACG525  GW5A-25
//    7 UART 115200 8N1             UART 115200 8N1
//   STK = high bytes of left-stick X,Y / right-stick X,Y (signed hex: 7F = positive limit)
//   TRG = LT/RT triggers; G = GUIDE, L/R = left/right stick clicks
//   D = directions; YAXB = face buttons; [ ] = LB RB; S = BACK, T = START
// ============================================================================
module oled_i2c #(
    parameter integer CLK_HZ     = 60_000_000,
    parameter integer I2C_HZ     = 400_000,
    parameter integer OLED_H     = 64,        // 64 (0.96") or 32 (0.91")
    parameter integer COL_OFFSET = 0,         // 0 = SSD1306, 2 = SH1106
    parameter [6:0]   ADDR0      = 7'h3C,     // first address to probe
    parameter integer FLIP       = 0,         // 1 = rotate 180 degrees if the text is upside down
    parameter integer PWR_MS     = 100        // wait for OLED power to stabilize after startup
)(
    input  wire        clk,
    input  wire        rst,
    // ---- I2C pins (open-drain) ----
    output wire        scl_low,     // 1 = pull SCL low
    output wire        sda_low,     // 1 = pull SDA low
    input  wire        sda_in,
    // ---- status to display ----
    input  wire         connected,
    input  wire         configured,
    input  wire         unsup,
    input  wire         fs,
    input  wire [2:0]   dev_type,
    input  wire         pad_link,
    input  wire [15:0]  dev_vid,
    input  wire [15:0]  dev_pid,
    input  wire [111:0] blk,         // 14 bytes: HID = raw packet, Xbox = gamepad block
    input  wire [15:0]  rep_cnt,
    input  wire [3:0]   dec_dir,     // {right, left, down, up}
    input  wire [3:0]   dec_btn,     // HID: buttons 4..1
    input  wire [15:0]  xb,          // Xbox: {block[3], block[2]}
    input  wire [7:0]   lt, rt, lx, ly, rx, ry,
    input  wire         dec_sel,
    input  wire         dec_sta,
    input  wire [3:0]   st_held,
    input  wire [3:0]   st_blink,
    output reg         oled_ok      // 1 = OLED acknowledged; display refresh is active
);
    // ======================================================================
    //  1. Write-only I2C master (START, n bytes, STOP), 4 phases per bit
    // ======================================================================
    localparam integer QDIV = (CLK_HZ + 4 * I2C_HZ - 1) / (4 * I2C_HZ);
    reg [15:0] qcnt;
    wire       qtick = (qcnt == QDIV - 1);
    always @(posedge clk) qcnt <= (rst || qtick) ? 16'd0 : qcnt + 16'd1;

    reg [1:0]  sda_s;
    always @(posedge clk) sda_s <= {sda_s[0], sda_in};

    localparam [1:0] I_IDLE = 2'd0, I_START = 2'd1, I_BIT = 2'd2, I_STOP = 2'd3;
    reg [1:0]  ist;
    reg [1:0]  q;
    reg [7:0]  sh;
    reg [3:0]  bitn;
    reg        lastb, ackb;
    reg        scl_l, sda_l;
    reg        i_start, i_done, i_nack;
    reg [7:0]  idx;                 // index of the NEXT byte to load
    reg [7:0]  byte_in;             // byte at idx (provided by the sequencer)
    reg        last_in;             // byte at idx is the last byte
    assign scl_low = scl_l;
    assign sda_low = sda_l;

    always @(posedge clk) begin
        i_done <= 1'b0;
        if (rst) begin
            ist <= I_IDLE; scl_l <= 1'b0; sda_l <= 1'b0; q <= 2'd0; i_nack <= 1'b0;
        end else if (ist == I_IDLE) begin
            if (i_start) begin
                ist <= I_START; q <= 2'd0; idx <= 8'd0; i_nack <= 1'b0;
            end
        end else if (qtick) begin
            q <= q + 2'd1;
            case (ist)
            I_START: case (q)
                2'd0: begin scl_l <= 1'b0; sda_l <= 1'b0; end      // SCL=1, SDA=1 (bus idle)
                2'd1: ;                                             // hold idle: t_BUF >= 1.3 us
                2'd2: sda_l <= 1'b1;                                // SDA falls while SCL=1: START
                2'd3: begin scl_l <= 1'b1; sh <= byte_in; lastb <= last_in; idx <= idx + 8'd1;
                            bitn <= 4'd0; ist <= I_BIT; end
            endcase
            I_BIT: case (q)
                2'd0: begin scl_l <= 1'b1; sda_l <= (bitn == 4'd8) ? 1'b0 : ~sh[7]; end
                2'd1: scl_l <= 1'b0;                                // SCL rises
                2'd2: if (bitn == 4'd8) ackb <= sda_s[1];           // sample ACK
                2'd3: begin
                    scl_l <= 1'b1;
                    if (bitn == 4'd8) begin
                        if (ackb)       begin i_nack <= 1'b1; ist <= I_STOP; end
                        else if (lastb)       ist <= I_STOP;
                        else begin sh <= byte_in; lastb <= last_in; idx <= idx + 8'd1;
                                   bitn <= 4'd0; end
                    end else begin
                        sh <= {sh[6:0], 1'b0}; bitn <= bitn + 4'd1;
                    end
                end
            endcase
            I_STOP: case (q)
                2'd0: begin scl_l <= 1'b1; sda_l <= 1'b1; end
                2'd1: scl_l <= 1'b0;                                // SCL rises
                2'd2: sda_l <= 1'b0;                                // SDA rises while SCL=1
                2'd3: begin ist <= I_IDLE; i_done <= 1'b1; end
            endcase
            default: ist <= I_IDLE;
            endcase
        end
    end

    // ======================================================================
    //  2. Text content: 8 lines x 16 characters
    // ======================================================================
    function [7:0] hx; input [3:0] n; begin
        hx = (n < 4'd10) ? (8'h30 + n) : (8'h37 + n);
    end endfunction
    function [15:0] hx2; input [7:0] b; begin hx2 = {hx(b[7:4]), hx(b[3:0])}; end endfunction
    function [31:0] hx4; input [15:0] w; begin hx4 = {hx2(w[15:8]), hx2(w[7:0])}; end endfunction
    function [7:0] flag; input on; input [7:0] c; begin flag = on ? c : "."; end endfunction
    function [7:0] ledc; input h; input b; begin ledc = h ? "#" : b ? "*" : "."; end endfunction

    wire [7:0] r0 = blk[ 7: 0], r1 = blk[15: 8], r2 = blk[23:16], r3 = blk[31:24],
               r4 = blk[39:32], r5 = blk[47:40], r6 = blk[55:48], r7 = blk[63:56];
    wire       is_x  = (dev_type == 3'd3) || (dev_type == 3'd4);
    wire       is_kb = (dev_type == 3'd1);
    wire [39:0] lab  = (dev_type == 3'd1) ? "KBD  " : (dev_type == 3'd2) ? "PAD  " :
                       (dev_type == 3'd3) ? "X360 " : "X360W";

    reg  [127:0] line_txt;          // line being drawn; first character in the high bits
    reg  [2:0]   tline;             // logical line whose text is requested
    always @* begin
        case (tline)
        3'd0: line_txt = {"USB ", fs ? "FS" : "LS", " > OLED   "};
        3'd1: if (unsup)            line_txt = "UNSUPPORTED DEV ";
              else if (configured)  line_txt = {lab, " ", hx4(dev_vid), ":", hx4(dev_pid), " "};
              else if (connected)   line_txt = "ENUMERATING...  ";
              else                  line_txt = "WAIT USB DEVICE ";
        3'd2: if (is_x) line_txt = {"STK L", hx2(lx), hx2(ly), " R", hx2(rx), hx2(ry), " "};
              else      line_txt = {"B0-3 ", hx2(r0), " ", hx2(r1), " ", hx2(r2), " ", hx2(r3)};
        3'd3: if (is_x) line_txt = {"TRG L", hx2(lt), " R", hx2(rt), " ",
                                    flag(xb[10], "G"), flag(xb[6], "L"), flag(xb[7], "R"), " "};
              else      line_txt = {"B4-7 ", hx2(r4), " ", hx2(r5), " ", hx2(r6), " ", hx2(r7)};
        3'd4: if (!configured)      line_txt = "                ";
              else if (is_kb)       line_txt = {"KEY ", hx2(r2), " ", hx2(r3), " ", hx2(r4), "    "};
              else if (is_x)        line_txt = {"D:", flag(dec_dir[0],"^"), flag(dec_dir[1],"v"),
                                                      flag(dec_dir[2],"<"), flag(dec_dir[3],">"),
                                                " ", flag(xb[15],"Y"), flag(xb[12],"A"),
                                                     flag(xb[14],"X"), flag(xb[13],"B"),
                                                " ", flag(xb[8],"["), flag(xb[9],"]"),
                                                     flag(dec_sel,"S"), flag(dec_sta,"T")};
              else line_txt = {"D:", flag(dec_dir[0],"^"), flag(dec_dir[1],"v"),
                                     flag(dec_dir[2],"<"), flag(dec_dir[3],">"),
                               " B:", flag(dec_btn[0],"1"), flag(dec_btn[1],"2"),
                                      flag(dec_btn[2],"3"), flag(dec_btn[3],"4"),
                               " ", flag(dec_sel,"S"), flag(dec_sta,"T")};
        3'd5: line_txt = {"LED ", ledc(st_held[0], st_blink[0]), ledc(st_held[1], st_blink[1]),
                                  ledc(st_held[2], st_blink[2]), ledc(st_held[3], st_blink[3]),
                          " N:", hx4(rep_cnt), " "};
        3'd6: if (configured && dev_type == 3'd4)
                  line_txt = pad_link ? "PAD1 LINKED     " : "PAD1 NOT LINKED ";
              else if (configured && dev_type == 3'd3)
                  line_txt = "WIRED XBOX 360  ";
              else
                  line_txt = "ACG525  GW5A-25 ";
        default: line_txt = "UART 115200 8N1 ";
        endcase
    end

    // ======================================================================
    //  3. Sequencer: initialize -> repeat (page commands, page data)
    // ======================================================================
    localparam integer NPAGE = (OLED_H == 32) ? 4 : 8;
    localparam [7:0] MUX   = (OLED_H == 32) ? 8'h1F : 8'h3F;
    localparam [7:0] COMP  = (OLED_H == 32) ? 8'h02 : 8'h12;
    localparam [7:0] CONTR = (OLED_H == 32) ? 8'h8F : 8'hCF;
    localparam integer NINIT = 25;

    function [7:0] init_cmd; input [7:0] i; begin
        case (i)
            8'd0:  init_cmd = 8'hAE;                         // display off
            8'd1:  init_cmd = 8'hD5;  8'd2:  init_cmd = 8'h80; // clock div
            8'd3:  init_cmd = 8'hA8;  8'd4:  init_cmd = MUX;   // multiplex
            8'd5:  init_cmd = 8'hD3;  8'd6:  init_cmd = 8'h00; // offset
            8'd7:  init_cmd = 8'h40;                         // start line 0
            8'd8:  init_cmd = 8'h8D;  8'd9:  init_cmd = 8'h14; // charge pump on
            8'd10: init_cmd = 8'h20;  8'd11: init_cmd = 8'h02; // page addressing
            8'd12: init_cmd = FLIP ? 8'hA0 : 8'hA1;          // segment remap
            8'd13: init_cmd = FLIP ? 8'hC0 : 8'hC8;          // COM scan
            8'd14: init_cmd = 8'hDA;  8'd15: init_cmd = COMP;  // COM pins
            8'd16: init_cmd = 8'h81;  8'd17: init_cmd = CONTR; // contrast
            8'd18: init_cmd = 8'hD9;  8'd19: init_cmd = 8'hF1; // precharge
            8'd20: init_cmd = 8'hDB;  8'd21: init_cmd = 8'h40; // VCOMH
            8'd22: init_cmd = 8'hA4;                         // RAM -> display
            8'd23: init_cmd = 8'hA6;                         // normal (not inverted)
            default: init_cmd = 8'hAF;                       // display on
        endcase
    end endfunction

    localparam [2:0] Q_PWR = 3'd0, Q_INIT = 3'd1, Q_INITW = 3'd2, Q_PCMD = 3'd3,
                     Q_PCMDW = 3'd4, Q_PDAT = 3'd5, Q_PDATW = 3'd6, Q_RETRY = 3'd7;
    localparam [1:0] T_INIT = 2'd0, T_PCMD = 2'd1, T_PDAT = 2'd2;

    reg [2:0]  qs;
    reg [1:0]  ttype;
    reg [2:0]  page;
    reg [6:0]  addr;
    reg [23:0] wcnt;
    wire [7:0] col_base = COL_OFFSET;

    // text + font for the data byte at idx (column = idx-2)
    wire [7:0] dcol  = idx - 8'd2;
    always @* tline = (OLED_H == 32) ? (page[1:0] + 3'd1) : page;
    wire [7:0] ch    = line_txt[127 - {dcol[6:3], 3'b000} -: 8];
    wire [7:0] fbits;
    font_rom u_font (.clk(clk), .ch(ch), .col(dcol[2:0]), .bits(fbits));

    // byte supplied to the I2C master
    always @* begin
        last_in = 1'b0;
        if (idx == 8'd0) byte_in = {addr, 1'b0};
        else case (ttype)
        T_INIT: if (idx == 8'd1) byte_in = 8'h00;
                else begin byte_in = init_cmd(idx - 8'd2); last_in = (idx == NINIT + 1); end
        T_PCMD: case (idx)
                    8'd1: byte_in = 8'h00;
                    8'd2: byte_in = 8'hB0 | page;
                    8'd3: byte_in = 8'h00 | col_base[3:0];
                    default: begin byte_in = 8'h10 | col_base[7:4]; last_in = 1'b1; end
                endcase
        default: if (idx == 8'd1) byte_in = 8'h40;
                 else begin byte_in = fbits; last_in = (idx == 8'd129); end
        endcase
    end

    always @(posedge clk) begin
        i_start <= 1'b0;
        if (rst) begin
            qs <= Q_PWR; wcnt <= 24'd0; addr <= ADDR0; oled_ok <= 1'b0; page <= 3'd0;
        end else case (qs)
        Q_PWR: begin                                   // wait for OLED power to stabilize (PWR_MS)
            wcnt <= wcnt + 24'd1;
            if (wcnt == CLK_HZ / 1000 * PWR_MS) qs <= Q_INIT;
        end
        Q_INIT:  if (ist == I_IDLE) begin ttype <= T_INIT; i_start <= 1'b1; qs <= Q_INITW; end
        Q_INITW: if (i_done) begin
            if (i_nack) begin                          // wrong address / no OLED
                oled_ok <= 1'b0;
                addr <= (addr == 7'h3C) ? 7'h3D : 7'h3C;
                wcnt <= 24'd0; qs <= Q_RETRY;
            end else begin
                oled_ok <= 1'b1; page <= 3'd0; qs <= Q_PCMD;
            end
        end
        Q_PCMD:  if (ist == I_IDLE) begin ttype <= T_PCMD; i_start <= 1'b1; qs <= Q_PCMDW; end
        Q_PCMDW: if (i_done) begin
            if (i_nack) begin oled_ok <= 1'b0; wcnt <= 24'd0; qs <= Q_RETRY; end
            else qs <= Q_PDAT;
        end
        Q_PDAT:  if (ist == I_IDLE) begin ttype <= T_PDAT; i_start <= 1'b1; qs <= Q_PDATW; end
        Q_PDATW: if (i_done) begin
            if (i_nack) begin oled_ok <= 1'b0; wcnt <= 24'd0; qs <= Q_RETRY; end
            else begin
                page <= (page == NPAGE - 1) ? 3'd0 : page + 3'd1;
                qs <= Q_PCMD;
            end
        end
        default: begin                                 // Q_RETRY: wait 10 ms, then initialize again
            wcnt <= wcnt + 24'd1;
            if (wcnt == CLK_HZ / 100) qs <= Q_INIT;
        end
        endcase
    end
endmodule
