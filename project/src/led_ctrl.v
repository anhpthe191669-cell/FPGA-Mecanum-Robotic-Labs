// ============================================================================
//  led_ctrl.v - 4 LEDs controlled by button states (from pad_decode)
//    Each PRESS of act[i] toggles LEDi blinking; while HELD, LEDi stays on.
//    START: disable all blinking     SELECT/BACK: toggle all blinking
//    No device: 4-LED chase pattern. Unsupported device: all 4 LEDs on.
// ============================================================================
module led_ctrl #(
    parameter integer CLK_HZ   = 60_000_000,
    parameter integer BLINK_HZ = 2
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       configured,
    input  wire       unsup,
    input  wire       upd,
    input  wire [3:0] act,
    input  wire       sel,
    input  wire       sta,
    output reg  [3:0] led,
    output reg  [3:0] held,
    output reg  [3:0] blink_en
);
    reg sel_d, sta_d;
    always @(posedge clk) begin
        if (rst || !configured) begin
            held <= 4'd0; sel_d <= 1'b0; sta_d <= 1'b0; blink_en <= 4'd0;
        end else if (upd) begin
            if (sta && !sta_d)      blink_en <= 4'd0;
            else if (sel && !sel_d) blink_en <= ~blink_en;
            else                    blink_en <= blink_en ^ (act & ~held);
            held <= act; sel_d <= sel; sta_d <= sta;
        end
    end

    localparam integer HALF = CLK_HZ / (2 * BLINK_HZ);
    reg [31:0] div;
    reg        blink;
    reg [1:0]  chase;
    always @(posedge clk) begin
        if (rst) begin
            div <= 0; blink <= 1'b0; chase <= 2'd0;
        end else if (div == HALF - 1) begin
            div <= 0; blink <= ~blink; chase <= chase + 2'd1;
        end else
            div <= div + 1;
    end

    always @(posedge clk) begin
        if (unsup)            led <= 4'b1111;
        else if (!configured) led <= 4'b0001 << chase;
        else                  led <= held | (blink_en & {4{blink}});
    end
endmodule
