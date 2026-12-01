`timescale 1ns/1ps
module tb_motor_driver;
  reg clk=0, rst_n=0, enable=0;
  reg signed [8:0] m1_cmd=0,m2_cmd=0,m3_cmd=0,m4_cmd=0;
  wire rp1,lp1,rp2,lp2,rp3,lp3,rp4,lp4;
  always #5 clk=~clk;
  motor_driver #(.CLK_FREQ_HZ(25600), .PWM_FREQ_HZ(100),
                 .RAMP_FREQ_HZ(1000), .RAMP_STEP(10), .MAX_DUTY(100)) dut (
    .clk(clk), .rst_n(rst_n), .enable(enable),
    .m1_cmd(m1_cmd),.m2_cmd(m2_cmd),.m3_cmd(m3_cmd),.m4_cmd(m4_cmd),
    .tlp_rpwm_1(rp1), .tlp_lpwm_1(lp1),
    .tlp_rpwm_2(rp2), .tlp_lpwm_2(lp2),
    .tlp_rpwm_3(rp3), .tlp_lpwm_3(lp3),
    .tlp_rpwm_4(rp4), .tlp_lpwm_4(lp4)
  );
  task cycles; input integer n; integer j; begin
    for(j=0;j<n;j=j+1) @(negedge clk);
  end endtask
  integer t;
  reg saw_zero, saw_negative;
  always @(negedge clk) if ((rp1 && lp1) || (rp2 && lp2) || (rp3 && lp3) || (rp4 && lp4))
    $fatal(1,"RPWM and LPWM cannot be active simultaneously");
  initial begin
    cycles(2); rst_n=1; enable=1;
    // Right strafe: M1 & M4 reverse, M2 & M3 forward.
    m1_cmd=-60; m2_cmd=60; m3_cmd=60; m4_cmd=-60;
    cycles(30);
    if (dut.current1 !== -10 || dut.current2 !== 10 ||
        dut.current3 !== 10 || dut.current4 !== -10)
       $fatal(1,"per-wheel ramp first step wrong");
    cycles(110);
    if (dut.current1 !== -50 || dut.current2 !== 50 ||
        dut.current3 !== 50 || dut.current4 !== -50)
       $fatal(1,"per-wheel ramp progression wrong");
    // M1 crosses zero explicitly before reversing direction.
    m1_cmd=60;
    saw_zero=0; saw_negative=0;
    for (t=0;t<360;t=t+1) begin
       @(negedge clk);
       if (dut.current1 == 0) saw_zero=1;
       if (dut.current1 > 0) begin
          saw_negative=1;
          if (!saw_zero) $fatal(1,"reverse direction without zero duty");
       end
    end
    if (!saw_negative) $fatal(1,"reverse command never reached positive PWM");
    enable=0;
    #1;
    if (rp1 || lp1 || rp2 || lp2 || rp3 || lp3 || rp4 || lp4)
       $fatal(1,"emergency disable must gate outputs immediately");
    cycles(2);
    if (dut.current1 !== 0 || dut.current2 !== 0 ||
        dut.current3 !== 0 || dut.current4 !== 0)
       $fatal(1,"disabled ramps must reset");
    $display("PASS tb_motor_driver"); $finish;
  end
endmodule
