create_clock -name clk   -period 20.000 -waveform {0 10.000} [get_ports {clk}]
create_clock -name clk60 -period 16.667 -waveform {0 8.333}  [get_nets {clk60}]
