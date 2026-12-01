# Gowin Baseline Project

This directory contains the `v3_mecanum_joystick_trai_PID/v3` baseline used by all six labs: the Gowin project file, build script, constraints, RTL, and six module testbenches. It replaces the previous v4 baseline.

- Project: `robot_gamepad_v3.gprj`
- Device: GW5A-LV25UG324C2/I1 / GW5A-25A
- HDL: Verilog-2001
- Board clock: 50 MHz
- Top module: `robot_gamepad_v3_top`

AUTO uses weighted integer PID and line-loss/all-sensor timeouts. MANUAL uses the left analog stick for translation, digital buttons for rotation, four-wheel Mecanum mixing, independent acceleration ramps, a coherent 60-to-50 MHz report transfer, and a report watchdog. Reset leaves AUTO disarmed until KEY1 is pressed; KEY2 selects MANUAL.

See [`sim/README.md`](sim/README.md) for the integrity checker, simulation commands, results, and test limitations. Comments are kept in English. The joystick scaler uses constant lookup tables in place of runtime integer division to shorten the combinational path, with the same default input/output behavior verified against the supplied arithmetic implementation. Other imported RTL logic is preserved. Two reference testbench assumptions were corrected, and scaling coverage was extended across all signed 8-bit inputs.

Gowin V1.9.11.01 Education completed synthesis, place-and-route, and bitstream generation in a separate verification directory. The final timing report has zero setup/hold violations under the supplied constraints, with reported Fmax values of 61.130 MHz (`clk`, required 50 MHz) and 90.252 MHz (`clk60`, required approximately 60 MHz). Build artifacts are excluded from this repository; the board has not been programmed or tested as part of this migration.

Open the project in Gowin EDA. Read the [setup and safety guide](../docs/SETUP.md) before programming the board. The RTL in this directory serves as the baseline to study and modify in each lab; save a commit or create a branch before making changes. No bitstream or place-and-route output is included.
