`timescale 1ns/1ps

// Two-flop synchronizer plus stability filter for five active-low line sensors.
module sensor_filter #(
    parameter integer FILTER_CYCLES = 10_000
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [4:0] sensor_in,
    output reg  [4:0] sensor_out,
    output reg        ready
);

    // Hold the motors disabled until the synchronizers and filters have settled.
    reg [31:0] startup_counter;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            startup_counter <= 32'd0;
            ready           <= 1'b0;
        end else if (!ready) begin
            if (startup_counter >= FILTER_CYCLES + 2) begin
                ready <= 1'b1;
            end else begin
                startup_counter <= startup_counter + 1'b1;
            end
        end
    end

    genvar i;
    generate
        for (i = 0; i < 5; i = i + 1) begin : bit_filter
            reg        sync1;
            reg        sync2;
            reg        candidate;
            reg [31:0] stable_counter;

            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    // 1 means "no line" for the active-low sensors.
                    sync1         <= 1'b1;
                    sync2         <= 1'b1;
                    candidate     <= 1'b1;
                    sensor_out[i] <= 1'b1;
                    stable_counter<= 32'd0;
                end else begin
                    sync1 <= sensor_in[i];
                    sync2 <= sync1;

                    if (sync2 != candidate) begin
                        candidate      <= sync2;
                        stable_counter <= 32'd0;
                    end else if (sensor_out[i] != candidate) begin
                        if ((FILTER_CYCLES <= 1) ||
                            (stable_counter >= FILTER_CYCLES - 1)) begin
                            sensor_out[i]  <= candidate;
                            stable_counter <= 32'd0;
                        end else begin
                            stable_counter <= stable_counter + 1'b1;
                        end
                    end else begin
                        stable_counter <= 32'd0;
                    end
                end
            end
        end
    endgenerate

endmodule
