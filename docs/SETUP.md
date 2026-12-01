# Environment Setup and Safety

## Software

1. Install Gowin EDA with the GW5A-25A device database.
2. Open `project/robot_gamepad_v4.gprj` and confirm that the target device is `GW5A-LV25UG324C2/I1`.
3. Use a Verilog simulator to run each lab's testbench. Compile each testbench together with the RTL module being tested.
4. Save a copy of the original project before making changes. Create a separate Git branch or working copy for each lab.

## Hardware

- An ACG525 board, a compatible programming cable, and a supply that meets the board's requirements.
- Line sensors and a gamepad/receiver for the labs that require them.
- Connect motors only through suitable drivers and use a separate motor supply. Check the actual wiring diagram and connect a common ground where required by the direct logic interface.
- Check the pin constraints in `project/src/robot_gamepad_v4.cst`. Do not guess FPGA pin assignments.

## Build Procedure

1. Open the project in Gowin EDA and confirm the top module, `robot_gamepad_v4_top`.
2. Build the project before making changes to verify the toolchain and target device configuration.
3. For module-level labs, create a dedicated testbench and reduce timing parameters to shorten simulation time.
4. Rebuild after making changes. Record the source commit/hash, parameter values, and tool version in your report.
5. Program the board only after a successful build and pinout review.

`project/build.tcl` is a script for `gw_sh`. To run it from PowerShell, open Gowin Shell or add `gw_sh` to your PATH. Some regular-I/O options may need to be enabled in the GUI as described in the project notes.

## Required Safety Precautions

- Never connect a motor directly to an FPGA pin.
- When testing each channel for the first time, remove the load or raise the wheels off the work surface, limit the supply current, and verify direction and stopping behavior with one motor.
- Disconnect power before changing wiring, drivers, batteries, or mechanical parts.
- Have an instructor supervise tests with the robot on the floor. Use an independent motor-power switch/cutoff for emergency stopping; the RTL's BACK button does not replace it.
- Do not conclude that radio disconnection is handled safely merely because unplugging the USB receiver was tested. The RTL does not currently use `pad_link` or a report-freshness watchdog to inhibit motor operation.

## Recording Test Evidence

For every log, photo, or video, record the lab, date, board, source code version, supply settings, simulator/tool, test conditions, and results. Do not publish images containing people's faces, Wi-Fi information, serial numbers, or personal data.
