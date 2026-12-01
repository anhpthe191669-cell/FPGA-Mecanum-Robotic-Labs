`timescale 1ns/1ps
module tb_pad_decode;
 reg clk=0, rst=1, report_valid=0;
 reg [2:0] dev_type=3'd2;
 reg [255:0] report=0;
 reg [6:0] rep_len=8;
 wire upd,axis_valid,sel,sta;
 wire [3:0] act,digital_act;
 wire signed [7:0] axis_x,axis_y;
 always #5 clk=~clk;
 pad_decode dut (
  .clk(clk), .rst(rst), .dev_type(dev_type), .report_valid(report_valid),
  .report(report), .rep_len(rep_len), .upd(upd), .act(act),
  .digital_act(digital_act), .axis_x(axis_x), .axis_y(axis_y),
  .axis_valid(axis_valid), .sel(sel), .sta(sta)
 );
 initial begin
  @(negedge clk); rst=0;
  report=0; report[7:0]=8'h70; report[15:8]=8'h80; report[47:40]=8'h0f;
  report_valid=1;
  @(negedge clk); report_valid=0;
  if (!upd || axis_x !== -8'sd16 || axis_y !== 8'sd0 || !axis_valid)
    $fatal(1,"small negative HID tilt was not preserved");
  report[7:0]=8'h40; report[15:8]=8'hc0; report_valid=1;
  @(negedge clk); report_valid=0;
  if (!upd || axis_x !== -8'sd64 || axis_y !== -8'sd64)
    $fatal(1,"HID negative axis scale incorrect");
  rep_len=4; report_valid=1;
  @(negedge clk); report_valid=0;
  if (upd) $fatal(1,"short HID report must not refresh drive watchdog");
  dev_type=3'd3; rep_len=14;
  report=0; report[15:8]=8'h14; report[48 +: 16]=16'h4000; report[64 +: 16]=16'hC000;
  report[31:24]=8'h80; // Xbox Y face button
  report_valid=1;
  @(negedge clk); report_valid=0;
  if (!upd || axis_x !== 8'sd64 || axis_y !== -8'sd64 || !digital_act[0])
    $fatal(1,"Xbox analog / face button mapping incorrect");
  $display("PASS tb_pad_decode"); $finish;
 end
endmodule
