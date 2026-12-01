`timescale 1ns/1ps
module tb_mecanum_mix;
 reg signed [8:0] f, s, r;
 wire signed [8:0] m1,m2,m3,m4;
 mecanum_mix #(.MAX_DUTY(100)) dut (
  .forward_cmd(f),.strafe_cmd(s),.rotate_cmd(r),
  .m1_cmd(m1),.m2_cmd(m2),.m3_cmd(m3),.m4_cmd(m4)
 );
 task check;
  input integer a,b,c,d;
  begin
   #2;
   if(m1 !== a || m2 !== b || m3 !== c || m4 !== d)
     $fatal(1,"for F=%0d S=%0d R=%0d: M1,M2,M3,M4 = %0d,%0d,%0d,%0d (expected %0d,%0d,%0d,%0d)",
            f,s,r,m1,m2,m3,m4,a,b,c,d);
  end
 endtask
 initial begin
  // Drive inputs after sensitivity lists are active, rather than relying
  // on declaration initialization to trigger the combinational mixer.
  #1; f=0; s=0; r=0;
  check(0,0,0,0);
  f=60; check(60,60,60,60);          // forward
  f=-60; check(-60,-60,-60,-60);     // backward
  f=0; s=60; check(-60,60,60,-60);   // strafe right
  s=-60; check(60,-60,-60,60);       // strafe left
  f=60; s=60; check(0,100,100,0);   // forward+right diagonal, clamp 120 to 100
  f=60; s=-60; check(100,0,0,100);   // forward+left diagonal
  f=-60; s=60; check(-100,0,0,-100);// backward+right diagonal
  f=-60; s=-60; check(0,-100,-100,0);// backward+left diagonal
  f=0; s=0; r=40; check(-40,40,-40,40); // clockwise rotate
  r=-40; check(40,-40,40,-40);         // counterclockwise rotate
  f=30; s=20; r=10; check(0,60,40,20);// combined
  $display("PASS tb_mecanum_mix"); $finish;
 end
endmodule
