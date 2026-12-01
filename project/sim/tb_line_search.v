`timescale 1ns/1ps
module tb_line_search;
  reg clk=0, rst_n=0, update_en=1;
  reg [4:0] sensor_out=5'b11011;
  wire signed [8:0] left_cmd, right_cmd;
  wire line_detected, search_active, fault_stop;
  always #5 clk = ~clk;
  line_search #(.PID_UPDATE_DIV(1), .LOST_LIMIT_TICKS(6),
                .ALL_BLACK_LIMIT_TICKS(4)) dut (
    .clk(clk), .rst_n(rst_n), .update_en(update_en),
    .sensor_out(sensor_out), .left_cmd(left_cmd), .right_cmd(right_cmd),
    .line_detected(line_detected), .search_active(search_active), .fault_stop(fault_stop)
  );
  task cycles; input integer n; integer j; begin
    for(j=0;j<n;j=j+1) @(negedge clk);
  end endtask
  initial begin
    cycles(2); rst_n=1;
    cycles(3);
    if (left_cmd !== right_cmd || !line_detected || fault_stop) $fatal(1,"center should be straight");
    sensor_out=5'b01111; // rightmost active-low line
    cycles(3);
    if (!(left_cmd > right_cmd) || fault_stop) $fatal(1,"right line must steer right");
    sensor_out=5'b11110; // leftmost active-low line
    cycles(3);
    if (!(left_cmd < right_cmd)) $fatal(1,"left line must steer left");
    sensor_out=5'b11111; // no line
    cycles(3);
    if (!search_active || fault_stop) $fatal(1,"lost line should search briefly");
    cycles(5);
    if (!fault_stop || left_cmd !== 0 || right_cmd !== 0) $fatal(1,"lost-line timeout must stop");
    sensor_out=5'b11011; cycles(2);
    if (fault_stop || !line_detected) $fatal(1,"recover when line returns");
    sensor_out=5'b00000; cycles(6);
    if (!fault_stop || left_cmd !== 0 || right_cmd !== 0) $fatal(1,"all black timeout must stop");
    $display("PASS tb_line_search"); $finish;
  end
endmodule
