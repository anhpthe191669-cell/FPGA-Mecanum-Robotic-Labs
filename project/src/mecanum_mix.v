`timescale 1ns/1ps
// X-roller mecanum, viewed from above:
//                   FRONT
//             M2 (FL)   M1 (FR)
//             M4 (RL)   M3 (RR)
// Positive forward => front; positive strafe => right;
// positive rotate => clockwise when viewed from above.
// Physical wheel axes must be mounted in the usual X pattern.
// Each signed command is 0..MAX_DUTY (or negative for reverse).
// Saturation of an individual wheel limits PWM without overflow.
module mecanum_mix #(
    parameter integer MAX_DUTY = 100
)(
    input wire signed [8:0] forward_cmd,
    input wire signed [8:0] strafe_cmd,
    input wire signed [8:0] rotate_cmd,
    output reg signed [8:0] m1_cmd, // Front right
    output reg signed [8:0] m2_cmd, // Front left
    output reg signed [8:0] m3_cmd, // Rear right
    output reg signed [8:0] m4_cmd  // Rear left
);
    function signed [8:0] clamp;
        input signed [10:0] value;
        begin
            if (value > MAX_DUTY) clamp = MAX_DUTY;
            else if (value < -MAX_DUTY) clamp = -MAX_DUTY;
            else clamp = value;
        end
    endfunction
    // 11-bit signed arithmetic safely holds the sum of three 9-bit inputs
    // while avoiding four 32-bit adders in an FPGA implementation.
    wire signed [10:0] f = forward_cmd;
    wire signed [10:0] s = strafe_cmd;
    wire signed [10:0] r = rotate_cmd;
    always @* begin
        m1_cmd = clamp(f - s - r); // FR
        m2_cmd = clamp(f + s + r); // FL
        m3_cmd = clamp(f + s - r); // RR
        m4_cmd = clamp(f - s + r); // RL
    end
endmodule
