// ============================================================================
//  usb_input_core.v - Shared core (runs on the 60 MHz PLL clock):
//    reset + LED self-test, LS/FS USB PHY, USB host, decoder, LEDs, UART, OLED.
//  The top level handles only the PLL and I/O pins.
// ============================================================================
module usb_input_core #(
    parameter integer CLK_HZ          = 60_000_000,
    parameter         LED_ACTIVE_LOW  = 0,
    parameter integer SELFTEST_MS     = 1000,
    parameter integer DEBOUNCE_MS     = 100,
    parameter integer RESET_MS        = 20,
    parameter integer RECOVER_MS      = 20,
    parameter integer OLED_H          = 64,
    parameter integer OLED_COL_OFFSET = 0,
    parameter integer OLED_FLIP       = 0,
    parameter integer OLED_PWR_MS     = 100
)(
    input  wire       clk,
    input  wire       pll_lock,
    input  wire       dp_i,
    input  wire       dm_i,
    output wire       dp_o,
    output wire       dm_o,
    output wire       oe,
    output wire [3:0] led,
    output wire       uart_tx,
    output wire       i2c_scl_low,
    output wire       i2c_sda_low,
    input  wire       i2c_sda_in,
    // Export gamepad state to the top level for AUTO/MANUAL selection.
    output wire       controller_ready,
    output wire [3:0] controller_act,    // {right/B, left/X, down/A, up/Y}
    output wire       controller_start,
    output wire       controller_back,
    output wire       controller_update,
    output wire [3:0] controller_digital,
    output wire signed [7:0] controller_x,
    output wire signed [7:0] controller_y,
    output wire       controller_axis_valid
);
    // ---------------- reset: wait for PLL lock ----------------
    reg [15:0] por_cnt = 16'd0;
    reg [1:0]  lock_s  = 2'b00;
    reg        rst     = 1'b1;
    always @(posedge clk) begin
        lock_s <= {lock_s[0], pll_lock};
        if (!lock_s[1])               por_cnt <= 16'd0;
        else if (por_cnt != 16'hFFFF) por_cnt <= por_cnt + 16'd1;
        rst <= (por_cnt != 16'hFFFF);
    end

    localparam integer ST_CYC = CLK_HZ / 1000 * SELFTEST_MS;
    reg [31:0] st_cnt = 32'd0;
    wire       st_on  = (st_cnt < ST_CYC);
    always @(posedge clk) if (st_on) st_cnt <= st_cnt + 32'd1;

    // ---------------- USB ----------------
    wire         phy_fs, bus_reset, ka_start, tx_start, tx_last, tx_load, tx_done, tx_busy;
    wire [7:0]   tx_data, rx_data;
    wire         rx_valid, rx_active, rx_eop, rx_err, bit_tick;
    wire [1:0]   line_state;
    wire         connected, configured, dev_unsup, pad_link, report_valid;
    wire [2:0]   dev_type;
    wire [15:0]  dev_vid, dev_pid;
    wire [255:0] report;
    wire [6:0]   rep_len;

    usb_phy #(.CLK_HZ(CLK_HZ)) u_phy (
        .clk(clk), .rst(rst), .fs(phy_fs),
        .dp_i(dp_i), .dm_i(dm_i), .dp_o(dp_o), .dm_o(dm_o), .oe(oe),
        .bus_reset(bus_reset), .ka_start(ka_start),
        .tx_start(tx_start), .tx_data(tx_data), .tx_last(tx_last),
        .tx_load(tx_load), .tx_done(tx_done), .tx_busy(tx_busy),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_active(rx_active),
        .rx_eop(rx_eop), .rx_err(rx_err),
        .line_state(line_state), .bit_tick(bit_tick)
    );

    usb_host #(
        .DEBOUNCE_MS(DEBOUNCE_MS), .RESET_MS(RESET_MS), .RECOVER_MS(RECOVER_MS)
    ) u_host (
        .clk(clk), .rst(rst),
        .bit_tick(bit_tick), .line_state(line_state), .phy_oe(oe), .phy_fs(phy_fs),
        .bus_reset(bus_reset), .ka_start(ka_start),
        .tx_start(tx_start), .tx_data(tx_data), .tx_last(tx_last),
        .tx_load(tx_load), .tx_done(tx_done), .tx_busy(tx_busy),
        .rx_data(rx_data), .rx_valid(rx_valid), .rx_active(rx_active),
        .rx_eop(rx_eop), .rx_err(rx_err),
        .connected(connected), .configured(configured), .dev_unsup(dev_unsup),
        .dev_type(dev_type), .dev_vid(dev_vid), .dev_pid(dev_pid), .pad_link(pad_link),
        .report_valid(report_valid), .report(report), .rep_len(rep_len)
    );

    // ---------------- decoding ----------------
    wire         upd, sel, sta, ev;
    wire [3:0]   act, digital_act, st_dir, st_hb, ev_n;
    wire signed [7:0] axis_x, axis_y;
    wire         axis_valid;
    wire [15:0]  st_xb;
    wire [7:0]   st_lt, st_rt, st_lx, st_ly, st_rx, st_ry, ev_kind;
    wire [111:0] st_blk, ev_blk;

    pad_decode u_dec (
        .clk(clk), .rst(rst), .dev_type(dev_type),
        .report_valid(report_valid), .report(report), .rep_len(rep_len),
        .upd(upd), .act(act), .digital_act(digital_act),
        .axis_x(axis_x), .axis_y(axis_y), .axis_valid(axis_valid),
        .sel(sel), .sta(sta),
        .st_dir(st_dir), .st_hb(st_hb), .st_xb(st_xb), .st_lt(st_lt), .st_rt(st_rt),
        .st_lx(st_lx), .st_ly(st_ly), .st_rx(st_rx), .st_ry(st_ry), .st_blk(st_blk),
        .ev(ev), .ev_kind(ev_kind), .ev_n(ev_n), .ev_blk(ev_blk)
    );

    // These signals share the 60 MHz clock. The top level must synchronize
    // them before use in the robot's 50 MHz clock domain.
    // A wireless receiver is not equivalent to a connected handset.
    assign controller_ready  = configured &&
                              ((dev_type != 3'd4) || pad_link);
    assign controller_act    = act;
    assign controller_start  = sta;
    assign controller_back   = sel;
    assign controller_update = upd;
    assign controller_digital = digital_act;
    assign controller_x = axis_x;
    assign controller_y = axis_y;
    assign controller_axis_valid = axis_valid;

    // ---------------- LED ----------------
    wire [3:0] led_ctrl_o, st_held, st_blink;
    led_ctrl #(.CLK_HZ(CLK_HZ)) u_led (
        .clk(clk), .rst(rst), .configured(configured), .unsup(dev_unsup),
        .upd(upd), .act(act), .sel(sel), .sta(sta),
        .led(led_ctrl_o), .held(st_held), .blink_en(st_blink)
    );
    wire [3:0] led_on = st_on ? 4'b1111 : led_ctrl_o;
    assign led = LED_ACTIVE_LOW ? ~led_on : led_on;

    // ---------------- UART ----------------
    report_uart #(.CLK_HZ(CLK_HZ)) u_uart (
        .clk(clk), .rst(rst), .configured(configured),
        .ev(ev), .ev_kind(ev_kind), .ev_n(ev_n), .ev_blk(ev_blk), .tx(uart_tx)
    );

    // ---------------- OLED ----------------
    reg [15:0] rep_cnt;
    always @(posedge clk) begin
        if (rst || !configured) rep_cnt <= 16'd0;
        else if (upd)           rep_cnt <= rep_cnt + 16'd1;
    end

    oled_i2c #(.CLK_HZ(CLK_HZ), .OLED_H(OLED_H), .COL_OFFSET(OLED_COL_OFFSET), .FLIP(OLED_FLIP), .PWR_MS(OLED_PWR_MS)) u_oled (
        .clk(clk), .rst(rst),
        .scl_low(i2c_scl_low), .sda_low(i2c_sda_low), .sda_in(i2c_sda_in),
        .connected(connected), .configured(configured), .unsup(dev_unsup), .fs(phy_fs),
        .dev_type(dev_type), .pad_link(pad_link), .dev_vid(dev_vid), .dev_pid(dev_pid),
        .blk(st_blk), .rep_cnt(rep_cnt),
        .dec_dir(st_dir), .dec_btn(st_hb), .xb(st_xb),
        .lt(st_lt), .rt(st_rt), .lx(st_lx), .ly(st_ly), .rx(st_rx), .ry(st_ry),
        .dec_sel(sel), .dec_sta(sta), .st_held(st_held), .st_blink(st_blink),
        .oled_ok()
    );
endmodule
