`timescale 1ns/1ps
// KEY1 arms/selects AUTO; KEY2 selects MANUAL.
// Left stick: Y = forward/back, X = right/left STRAFE (Mecanum).
// D-pad / Y-A = forward/back; D-pad left/right / X-B = in-place rotation.
// Left stick and D-pad rotate can be combined; all commands are per-wheel.
// USB frames arrive coherently through controller_cdc (60 -> 50 MHz).
// Missing reports, lost USB or BACK/SELECT disable manual PWM immediately.
module gamepad_mode_control #(
    parameter integer CLK_FREQ_HZ = 50_000_000,
    parameter integer CMD_TIMEOUT_MS = 250,
    parameter integer DEADZONE = 18,
    parameter integer ANALOG_THROTTLE_MAX = 80,
    parameter integer ANALOG_STRAFE_MAX = 75,
    parameter integer DIGITAL_THROTTLE = 65,
    parameter integer DIGITAL_ROTATE = 42,
    parameter integer MANUAL_MAX_DUTY = 100
)(
    input wire clk,
    input wire rst_n,
    input wire mode_auto_key_n,
    input wire mode_manual_key_n,
    input wire controller_ready_async,
    input wire controller_update,
    input wire [3:0] controller_digital,
    input wire signed [7:0] controller_x,
    input wire signed [7:0] controller_y,
    input wire controller_axis_valid,
    input wire controller_back,
    output reg manual_mode,
    output reg auto_armed,
    output wire manual_drive_enable,
    output wire controller_ready,
    output wire emergency_stop,
    output wire signed [8:0] m1_cmd,
    output wire signed [8:0] m2_cmd,
    output wire signed [8:0] m3_cmd,
    output wire signed [8:0] m4_cmd
);
    localparam integer WATCHDOG_LIMIT = (CLK_FREQ_HZ / 1000) * CMD_TIMEOUT_MS;
    reg ready_s1, ready_s2;
    reg auto_s1, auto_s2, manual_s1, manual_s2;
    reg [31:0] report_age;
    wire report_fresh = (report_age < WATCHDOG_LIMIT);
    assign controller_ready = ready_s2;
    assign emergency_stop = controller_back;
    assign manual_drive_enable = manual_mode && ready_s2 && report_fresh && !controller_back;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ready_s1 <= 1'b0; ready_s2 <= 1'b0;
            auto_s1 <= 1'b1; auto_s2 <= 1'b1;
            manual_s1 <= 1'b1; manual_s2 <= 1'b1;
            manual_mode <= 1'b0;
            auto_armed <= 1'b0;
            report_age <= WATCHDOG_LIMIT;
        end else begin
            ready_s1 <= controller_ready_async;
            ready_s2 <= ready_s1;
            auto_s1 <= mode_auto_key_n;
            auto_s2 <= auto_s1;
            manual_s1 <= mode_manual_key_n;
            manual_s2 <= manual_s1;
            if (!auto_s2) begin
                manual_mode <= 1'b0;
                auto_armed <= 1'b1;
            end else if (!manual_s2) begin
                manual_mode <= 1'b1;
            end
            if (!ready_s2 || !manual_mode)
                report_age <= WATCHDOG_LIMIT;
            else if (controller_update)
                report_age <= 32'd0;
            else if (report_age < WATCHDOG_LIMIT)
                report_age <= report_age + 1'b1;
        end
    end

    // Scale with a deadzone. -128 also maps to full negative deflection.
    function integer scale_axis;
        input signed [7:0] axis;
        input integer max_speed;
        integer magnitude;
        begin
            magnitude = (axis < 0) ? -axis : axis;
            if (magnitude <= DEADZONE) scale_axis = 0;
            else begin
                if (magnitude > 127) magnitude = 127;
                scale_axis = ((magnitude - DEADZONE) * max_speed) / (127 - DEADZONE);
                if (axis < 0) scale_axis = -scale_axis;
            end
        end
    endfunction

    // Evaluate the constant-parameter scaling at elaboration, rather than
    // putting integer division on the 50 MHz wheel-command path. Each ROM
    // entry preserves scale_axis exactly, including negative full scale.
    reg signed [31:0] throttle_lut [0:255];
    reg signed [31:0] strafe_lut [0:255];
    integer axis_index;
    initial begin
        for (axis_index = 0; axis_index < 256; axis_index = axis_index + 1) begin
            throttle_lut[axis_index] = scale_axis(axis_index, ANALOG_THROTTLE_MAX);
            strafe_lut[axis_index] = scale_axis(axis_index, ANALOG_STRAFE_MAX);
        end
    end

    integer drive, strafe, rotate;
    reg signed [8:0] forward_request, strafe_request, rotate_request;
    always @* begin
        drive = controller_axis_valid ? $signed(throttle_lut[{controller_y}]) : 0;
        strafe = controller_axis_valid ? $signed(strafe_lut[{controller_x}]) : 0;
        rotate = 0;
        // Digital forward/back overrides only Y. Analog X can still strafe.
        if (controller_digital[0] && !controller_digital[1]) drive = DIGITAL_THROTTLE;
        else if (controller_digital[1] && !controller_digital[0]) drive = -DIGITAL_THROTTLE;
        else if (controller_digital[0] && controller_digital[1]) drive = 0;
        // Rotation is independent of analog left-stick strafe.
        if (controller_digital[2] && !controller_digital[3]) rotate = -DIGITAL_ROTATE;
        else if (controller_digital[3] && !controller_digital[2]) rotate = DIGITAL_ROTATE;
        forward_request = 9'sd0;
        strafe_request = 9'sd0;
        rotate_request = 9'sd0;
        if (manual_drive_enable) begin
            forward_request = drive;
            strafe_request = strafe;
            rotate_request = rotate;
        end
    end

    mecanum_mix #(.MAX_DUTY(MANUAL_MAX_DUTY)) u_mecanum (
        .forward_cmd(forward_request),
        .strafe_cmd(strafe_request),
        .rotate_cmd(rotate_request),
        .m1_cmd(m1_cmd), .m2_cmd(m2_cmd),
        .m3_cmd(m3_cmd), .m4_cmd(m4_cmd)
    );
endmodule
