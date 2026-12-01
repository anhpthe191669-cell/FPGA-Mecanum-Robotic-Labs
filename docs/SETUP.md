# Environment Setup and Safety

## Software

1. Install Gowin EDA with the GW5A-25A device database.
2. Open `project/robot_gamepad_v3.gprj` and confirm that the target device is `GW5A-LV25UG324C2/I1`.
3. Install Icarus Verilog and Python 3 to run the included module testbenches and integrity checker. See the [simulation guide](../project/sim/README.md). Compile each additional lab testbench together with its RTL dependencies.
4. Save a copy of the original project before making changes. Create a separate Git branch or working copy for each lab.

## Hardware

- An ACG525 board, a compatible programming cable, and a supply that meets the board's requirements.
- Line sensors and a gamepad/receiver for the labs that require them.
- Connect motors only through suitable drivers and use a separate motor supply. Check the actual wiring diagram and connect a common ground where required by the direct logic interface.
- Check the pin constraints in `project/src/robot_gamepad_v3.cst`. Do not guess FPGA pin assignments. Confirm M1/front-right, M2/front-left, M3/rear-right, M4/rear-left and the Mecanum X roller arrangement before testing motion.

## Build Procedure

1. Open the project in Gowin EDA and confirm the top module, `robot_gamepad_v3_top`.
2. Build the project before making changes to verify the toolchain and target device configuration.
3. For module-level labs, create a dedicated testbench and reduce timing parameters to shorten simulation time.
4. Rebuild after making changes. Record the source commit/hash, parameter values, and tool version in your report.
5. Program the board only after a successful build and pinout review.

`project/build.tcl` is a script for `gw_sh`. To run it from PowerShell, open Gowin Shell or add `gw_sh` to your PATH, then run these commands from the repository root:

```powershell
cd project
gw_sh build.tcl
```

The script enables CPU, SSPI, and I2C pins as regular GPIO. Confirm equivalent settings in the GUI and review all synthesis, place-and-route, and timing messages before programming.

## Mode Selection and Control

- Reset selects AUTO but leaves it disarmed. Press KEY1 to arm/select AUTO; press KEY2 to select MANUAL. KEY1 has priority when both keys are held.
- In MANUAL, the left stick controls forward/backward and sideways motion. D-pad left/right or X/B rotates the robot; D-pad up/down or Y/A overrides forward/backward input. Rotation and analog translation can be combined.
- The default AUTO controller updates at 1 kHz from the 10 kHz control enable. It searches briefly on line loss, stops after approximately 500 ms without a line, and stops after approximately 120 ms with all sensors active. These faults clear automatically when an ordinary line pattern returns.
- MANUAL requires controller readiness and a decoded report within the preceding 250 ms. BACK/SELECT inhibits MANUAL drive. For a wireless Xbox 360 receiver, `pad_link` is also required.

## Required Safety Precautions

- Never connect a motor directly to an FPGA pin.
- When testing each channel for the first time, remove the load or raise the wheels off the work surface, limit the supply current, and verify direction and stopping behavior with one motor.
- Disconnect power before changing wiring, drivers, batteries, or mechanical parts.
- Have an instructor supervise tests with the robot on the floor. Use an independent motor-power switch/cutoff for emergency stopping; the RTL's BACK button does not replace it.
- Test USB receiver removal, handset radio disconnection, stale reports, and BACK separately. The watchdog and `pad_link` checks affect MANUAL only; their real-device behavior still requires testing. Fault recovery or fresh reports can automatically re-enable motion while a mode remains selected.

## Recording Test Evidence

For every log, photo, or video, record the lab, date, board, source code version, supply settings, simulator/tool, test conditions, and results. Do not publish images containing people's faces, Wi-Fi information, serial numbers, or personal data.
