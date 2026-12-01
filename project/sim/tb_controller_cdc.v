`timescale 1ns/1ps
module tb_controller_cdc;
  reg src_clk=0, dst_clk=0, rst_n=0, src_update=0;
  reg [3:0] src_digital=0;
  reg signed [7:0] src_x=0, src_y=0;
  reg src_axis_valid=0, src_back=0;
  wire dst_update, dst_axis_valid, dst_back;
  wire [3:0] dst_digital;
  wire signed [7:0] dst_x, dst_y;
  integer updates=0;
  always #8 src_clk=~src_clk;
  always #10 dst_clk=~dst_clk;
  controller_cdc dut (
    .src_clk(src_clk), .dst_clk(dst_clk), .rst_n(rst_n),
    .src_update(src_update), .src_digital(src_digital),
    .src_x(src_x), .src_y(src_y), .src_axis_valid(src_axis_valid),
    .src_back(src_back), .dst_update(dst_update),
    .dst_digital(dst_digital), .dst_x(dst_x), .dst_y(dst_y),
    .dst_axis_valid(dst_axis_valid), .dst_back(dst_back)
  );
  always @(negedge dst_clk) if (dst_update) begin
    updates=updates+1;
    if (updates == 1) begin
      if (dst_digital !== 4'b0010 || dst_x !== -8'sd64 || dst_y !== 8'sd91 ||
          !dst_axis_valid || dst_back) $fatal(1,"CDC sample 1 corrupted");
    end else if (updates == 2) begin
      if (dst_digital !== 4'b1000 || dst_x !== 8'sd24 || dst_y !== -8'sd41 ||
          !dst_back) $fatal(1,"CDC sample 2 corrupted");
    end else $fatal(1,"unexpected extra CDC update");
  end
  initial begin
    #35; rst_n=1;
    @(negedge src_clk); src_digital=4'b0010; src_x=-8'sd64; src_y=8'sd91;
    src_axis_valid=1; src_update=1;
    @(negedge src_clk); src_update=0;
    repeat(15) @(negedge src_clk);
    src_digital=4'b1000; src_x=8'sd24; src_y=-8'sd41; src_back=1; src_update=1;
    @(negedge src_clk); src_update=0;
    repeat(16) @(negedge dst_clk);
    if (updates != 2) $fatal(1,"expected 2 CDC reports, saw %0d", updates);
    $display("PASS tb_controller_cdc"); $finish;
  end
endmodule
