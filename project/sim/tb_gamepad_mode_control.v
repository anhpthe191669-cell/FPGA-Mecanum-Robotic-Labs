`timescale 1ns/1ps
module tb_gamepad_mode_control;
 reg clk=0, rst_n=0, mode_auto_key_n=1, mode_manual_key_n=1;
 reg controller_ready_async=0, controller_update=0;
 reg [3:0] controller_digital=0;
 reg signed [7:0] controller_x=0, controller_y=0;
 reg controller_axis_valid=0, controller_back=0;
 wire manual_mode, auto_armed, manual_drive_enable, controller_ready, emergency_stop;
  wire signed [8:0] m1,m2,m3,m4;
  integer axis_value, magnitude, expected_drive, expected_strafe;
 always #5 clk=~clk;
 gamepad_mode_control #(.CLK_FREQ_HZ(1000), .CMD_TIMEOUT_MS(20)) dut (
  .clk(clk), .rst_n(rst_n), .mode_auto_key_n(mode_auto_key_n),
  .mode_manual_key_n(mode_manual_key_n), .controller_ready_async(controller_ready_async),
  .controller_update(controller_update), .controller_digital(controller_digital),
  .controller_x(controller_x), .controller_y(controller_y),
  .controller_axis_valid(controller_axis_valid), .controller_back(controller_back),
  .manual_mode(manual_mode), .auto_armed(auto_armed),
  .manual_drive_enable(manual_drive_enable), .controller_ready(controller_ready),
  .emergency_stop(emergency_stop),
  .m1_cmd(m1), .m2_cmd(m2), .m3_cmd(m3), .m4_cmd(m4)
 );
 task cycles; input integer n; integer j; begin for(j=0;j<n;j=j+1) @(negedge clk); end endtask
 task heartbeat; begin controller_update=1; cycles(1); controller_update=0; cycles(1); end endtask
 initial begin
  cycles(2); rst_n=1;
  cycles(3);
  if (manual_mode || auto_armed) $fatal(1,"reset must not auto-arm");
  mode_manual_key_n=0; cycles(3); mode_manual_key_n=1;
  controller_ready_async=1; controller_axis_valid=1;
  cycles(4); // allow two-stage ready synchronizer before first report
  controller_x=8'sd90; controller_y=8'sd0;
  heartbeat(); cycles(3);
  if (!manual_mode || !manual_drive_enable ||
      !(m1<0 && m2>0 && m3>0 && m4<0))
    $fatal(1,"left stick right must STRAFE right");
  controller_x=-8'sd90; heartbeat();
  if (!(m1>0 && m2<0 && m3<0 && m4>0))
    $fatal(1,"left stick left must STRAFE left");
  controller_x=8'sd90; controller_y=8'sd90; heartbeat();
  // Default gains differ: Y=90 gives F=52, X=90 gives S=49.
  // The mixer therefore produces {3,100,100,3}, including saturation.
  if (!(m1==3 && m2==100 && m3==100 && m4==3))
    $fatal(1,"diagonal mixing must respect unequal analog gains and saturation");
  // Equal scaled requests (F=S=49) should drive only M2 and M3.
  controller_y=8'sd85; heartbeat();
  if (!(m1==0 && m2==98 && m3==98 && m4==0))
    $fatal(1,"equal forward/strafe requests should drive M2 and M3 only");
  // Exhaust all signed 8-bit values against the arithmetic specification.
  // This also covers both deadzone edges and the special -128 endpoint.
  for (axis_value=-128; axis_value<=127; axis_value=axis_value+1) begin
   controller_x=axis_value; controller_y=axis_value; heartbeat();
   magnitude=(axis_value<0) ? -axis_value : axis_value;
   if (magnitude>127) magnitude=127;
   expected_drive=(magnitude<=18) ? 0 : ((magnitude-18)*80)/109;
   expected_strafe=(magnitude<=18) ? 0 : ((magnitude-18)*75)/109;
   if (axis_value<0) begin
    expected_drive=-expected_drive; expected_strafe=-expected_strafe;
   end
   if (dut.drive !== expected_drive || dut.strafe !== expected_strafe)
    $fatal(1,"axis %0d: drive/strafe %0d/%0d, expected %0d/%0d",
           axis_value,dut.drive,dut.strafe,expected_drive,expected_strafe);
  end
  controller_x=0; controller_y=0;
  controller_digital=4'b1000; heartbeat();
  if (!(m1<0 && m2>0 && m3<0 && m4>0))
    $fatal(1,"Dpad right should rotate clockwise");
  controller_digital=0; controller_back=1; cycles(1);
  if (manual_drive_enable || m1 != 0 || m2 != 0 || m3 != 0 || m4 != 0)
    $fatal(1,"BACK must stop all four wheels");
  controller_back=0; heartbeat();
  cycles(22);
  if (manual_drive_enable || m1 != 0 || m2 != 0 || m3 != 0 || m4 != 0)
    $fatal(1,"watchdog timeout must stop all four wheels");
  mode_auto_key_n=0; cycles(3); mode_auto_key_n=1;
  if (manual_mode || !auto_armed) $fatal(1,"KEY1 should arm AUTO");
  $display("PASS tb_gamepad_mode_control"); $finish;
 end
endmodule
