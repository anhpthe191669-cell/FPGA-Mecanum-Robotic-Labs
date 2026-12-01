`timescale 1ns/1ps

// Decode five active-low sensors into one-hot steering commands.
// Assumed order: sensor_out[0] is far left and sensor_out[4] is far right.
module line_search (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       update_en,
    input  wire [4:0] sensor_out,
    output reg        forward,
    output reg        turn_left,
    output reg        turn_left_strong,
    output reg        turn_right,
    output reg        turn_right_strong,
    output reg        search,
    output reg        search_left
);

    // Sensor LEDs turn on when their active-low outputs are 0.
    wire [4:0] line_seen;
    assign line_seen = ~sensor_out;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            forward          <= 1'b0;
            turn_left        <= 1'b0;
            turn_left_strong <= 1'b0;
            turn_right       <= 1'b0;
            turn_right_strong<= 1'b0;
            search           <= 1'b0;
            search_left      <= 1'b0;
        end else if (update_en) begin
            // Defaults guarantee that the six command outputs stay one-hot.
            forward          <= 1'b0;
            turn_left        <= 1'b0;
            turn_left_strong <= 1'b0;
            turn_right       <= 1'b0;
            turn_right_strong<= 1'b0;
            search           <= 1'b0;

            // All five sensors on is a horizontal marker. Keep driving forward
            // so the car leaves the marker.
            if (line_seen == 5'b11111) begin
                forward <= 1'b1;
            end else if (line_seen == 5'b00000) begin
                // No sensor sees the line: continue searching toward the
                // direction in which the line was most recently observed.
                search <= 1'b1;
            end else if (line_seen[0] && !line_seen[4]) begin
                // Far-left sensor has priority even when the centre sensor is
                // also active. This lets the car react before leaving line.
                turn_left_strong <= 1'b1;
                search_left      <= 1'b1;
            end else if (line_seen[4] && !line_seen[0]) begin
                turn_right_strong <= 1'b1;
                search_left       <= 1'b0;
            end else if (line_seen[1] && !line_seen[3]) begin
                turn_left   <= 1'b1;
                search_left <= 1'b1;
            end else if (line_seen[3] && !line_seen[1]) begin
                turn_right <= 1'b1;
                search_left<= 1'b0;
            end else if (line_seen[2]) begin
                forward <= 1'b1;
            end else if (line_seen[0] || line_seen[1]) begin
                turn_left   <= 1'b1;
                search_left <= 1'b1;
            end else if (line_seen[3] || line_seen[4]) begin
                turn_right <= 1'b1;
                search_left<= 1'b0;
            end else begin
                search <= 1'b1;
            end
        end
    end

endmodule
