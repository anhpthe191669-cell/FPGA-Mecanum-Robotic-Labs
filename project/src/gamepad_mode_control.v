// ============================================================================
// gamepad_mode_control.v - V4 mecanum
//
// KEY1 chọn AUTO, KEY2 chọn MANUAL; BACK chỉ dừng MANUAL.
// act[0..3] = tiến, lùi, trái, phải. Bốn PWM và bốn bit đảo chiều cho phép
// bánh mecanum chạy tiến/lùi, trượt ngang và đi chéo theo cấu hình con lăn X.
// ============================================================================
module gamepad_mode_control #(
    parameter [7:0] MANUAL_PWM = 8'd80
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       mode_auto_key_n,
    input  wire       mode_manual_key_n,
    input  wire       controller_ready_async,
    input  wire [3:0] controller_act_async,
    input  wire       controller_back_async,

    output reg        manual_mode,
    output wire       manual_drive_enable,
    output wire       controller_ready,
    output wire       emergency_stop,
    output reg        manual_vector_valid,
    output reg  [7:0] manual_m1_duty,
    output reg  [7:0] manual_m2_duty,
    output reg  [7:0] manual_m3_duty,
    output reg  [7:0] manual_m4_duty,
    output reg  [3:0] manual_reverse_mask
);
    // Đồng bộ các tín hiệu tay cầm và phím chọn mode về clock 50 MHz.
    reg       ready_s1, ready_s2;
    reg [3:0] act_s1, act_s2;
    reg       auto_key_s1, auto_key_s2;
    reg       manual_key_s1, manual_key_s2;
    reg       back_s1, back_s2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ready_s1 <= 1'b0;
            ready_s2 <= 1'b0;
            act_s1 <= 4'b0000;
            act_s2 <= 4'b0000;
            auto_key_s1 <= 1'b1;
            auto_key_s2 <= 1'b1;
            manual_key_s1 <= 1'b1;
            manual_key_s2 <= 1'b1;
            back_s1 <= 1'b0;
            back_s2 <= 1'b0;
            manual_mode <= 1'b0;
        end else begin
            ready_s1 <= controller_ready_async;
            ready_s2 <= ready_s1;
            act_s1 <= controller_act_async;
            act_s2 <= act_s1;
            auto_key_s1 <= mode_auto_key_n;
            auto_key_s2 <= auto_key_s1;
            manual_key_s1 <= mode_manual_key_n;
            manual_key_s2 <= manual_key_s1;
            back_s1 <= controller_back_async;
            back_s2 <= back_s1;

            // AUTO được ưu tiên nếu nhấn hai phím cùng lúc.
            if (!auto_key_s2)
                manual_mode <= 1'b0;
            else if (!manual_key_s2)
                manual_mode <= 1'b1;
        end
    end

    assign controller_ready = ready_s2;
    assign manual_drive_enable = manual_mode && ready_s2 && !back_s2;
    assign emergency_stop = back_s2;

    // M1 = trước-phải, M2 = trước-trái,
    // M3 = sau-phải,  M4 = sau-trái.
    // reverse_mask[3:0] tương ứng {M4,M3,M2,M1}; bit 1 đảo bánh đó.
    always @* begin
        manual_vector_valid = 1'b0;
        manual_m1_duty = 8'd0;
        manual_m2_duty = 8'd0;
        manual_m3_duty = 8'd0;
        manual_m4_duty = 8'd0;
        manual_reverse_mask = 4'b0000;

        if (manual_drive_enable) begin
            if (act_s2[0] && !act_s2[1]) begin
                // Tiến, tiến-trái hoặc tiến-phải.
                manual_vector_valid = 1'b1;
                if (act_s2[2] && !act_s2[3]) begin
                    // Chéo tiến-trái: M1 + M4.
                    manual_m1_duty = MANUAL_PWM;
                    manual_m4_duty = MANUAL_PWM;
                end else if (act_s2[3] && !act_s2[2]) begin
                    // Chéo tiến-phải: M2 + M3.
                    manual_m2_duty = MANUAL_PWM;
                    manual_m3_duty = MANUAL_PWM;
                end else begin
                    manual_m1_duty = MANUAL_PWM;
                    manual_m2_duty = MANUAL_PWM;
                    manual_m3_duty = MANUAL_PWM;
                    manual_m4_duty = MANUAL_PWM;
                end
            end else if (act_s2[1] && !act_s2[0]) begin
                // Lùi, lùi-trái hoặc lùi-phải.
                manual_vector_valid = 1'b1;
                if (act_s2[2] && !act_s2[3]) begin
                    // Chéo lùi-trái: M2 + M3 chạy lùi.
                    manual_m2_duty = MANUAL_PWM;
                    manual_m3_duty = MANUAL_PWM;
                    manual_reverse_mask = 4'b0110;
                end else if (act_s2[3] && !act_s2[2]) begin
                    // Chéo lùi-phải: M1 + M4 chạy lùi.
                    manual_m1_duty = MANUAL_PWM;
                    manual_m4_duty = MANUAL_PWM;
                    manual_reverse_mask = 4'b1001;
                end else begin
                    manual_m1_duty = MANUAL_PWM;
                    manual_m2_duty = MANUAL_PWM;
                    manual_m3_duty = MANUAL_PWM;
                    manual_m4_duty = MANUAL_PWM;
                    manual_reverse_mask = 4'b1111;
                end
            end else if (act_s2[2] && !act_s2[3]) begin
                // Trượt ngang trái: M1/M4 tiến, M2/M3 lùi.
                manual_vector_valid = 1'b1;
                manual_m1_duty = MANUAL_PWM;
                manual_m2_duty = MANUAL_PWM;
                manual_m3_duty = MANUAL_PWM;
                manual_m4_duty = MANUAL_PWM;
                manual_reverse_mask = 4'b0110;
            end else if (act_s2[3] && !act_s2[2]) begin
                // Trượt ngang phải: M1/M4 lùi, M2/M3 tiến.
                manual_vector_valid = 1'b1;
                manual_m1_duty = MANUAL_PWM;
                manual_m2_duty = MANUAL_PWM;
                manual_m3_duty = MANUAL_PWM;
                manual_m4_duty = MANUAL_PWM;
                manual_reverse_mask = 4'b1001;
            end
        end
    end
endmodule
