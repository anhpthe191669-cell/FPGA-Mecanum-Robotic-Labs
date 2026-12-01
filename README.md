# FPGA-Mecanum-Robotic-Labs

**Six hands-on digital design labs using Verilog and a line-following Mecanum robot.**

This repository provides learning materials for the **Gowin ACG525 / GW5A-25A** board using **Verilog-2001**. The labs progress from counters, input synchronization, and displays to line-sensor processing, four-motor control, and USB gamepad integration.

## Robot Demonstration Videos

Click the thumbnail below to watch the robot in operation.

[![Watch the FPGA Mecanum robot demonstration](https://img.youtube.com/vi/5Hn3e_eYzBw/hqdefault.jpg)](https://www.youtube.com/shorts/5Hn3e_eYzBw)

## Lab Overview

Open each lab guide for its objectives, tasks, test cases, and submission requirements. Complete the labs in order, from Lab 01 to Lab 06.

| Lab | Main Topics | Reference RTL |
|---|---|---|
| [Lab 01 — Counters and Timing](labs/Lab01-Counters-and-Timing/README.md) | Reset, clock enables, and a decimal counter from 0 to 9 | [`clk.v`](project/src/clk.v) |
| [Lab 02 — Input Synchronization and Filtering](labs/Lab02-Synchronization-and-Filtering/README.md) | Sensor input synchronization, glitch filtering, and latency measurement | [`debound.v`](project/src/debound.v) |
| [Lab 03 — FSM and Seven-Segment Display](labs/Lab03-Seven-Segment-Display/README.md) | BCD display, serial shifting, and output latching through a 74HC595 | [`seg7_74hc595.v`](project/src/seg7_74hc595.v) |
| [Lab 04 — Line Sensors and PID Control](labs/Lab04-Line-Sensor-Control/README.md) | Five active-low sensors, weighted error, integer PID, and line-loss timeouts | [`line_search.v`](project/src/line_search.v) |
| [Lab 05 — PWM and Motor Drivers](labs/Lab05-PWM-Motor-Driver/README.md) | Signed wheel commands, PWM, calibration, and independent acceleration ramps | [`motor_4_banh_doc_lap.v`](project/src/motor_4_banh_doc_lap.v) |
| [Lab 06 — AUTO/MANUAL and USB Gamepad Integration](labs/Lab06-AUTO-MANUAL-and-USB-Gamepad-Integration/README.md) | AUTO arming, analog left-stick Mecanum control, CDC, and a report watchdog | [`robot_gamepad_v3_top.v`](project/src/robot_gamepad_v3_top.v) |

## Repository Structure

```text
FPGA-Mecanum-Robotic-Labs/
├── README.md
├── CONTRIBUTING.md
├── docs/
│   ├── SETUP.md                         # Setup, build, and safety guide
│   ├── REPORT_TEMPLATE.md               # Lab report template
│   └── GITHUB_SETUP.md                  # Git/GitHub guide
├── labs/
│   ├── Lab01-Counters-and-Timing/
│   ├── Lab02-Synchronization-and-Filtering/
│   ├── Lab03-Seven-Segment-Display/
│   ├── Lab04-Line-Sensor-Control/
│   ├── Lab05-PWM-Motor-Driver/
│   └── Lab06-AUTO-MANUAL-and-USB-Gamepad-Integration/
└── project/
    ├── README.md                        # Baseline project information
    ├── UPSTREAM.md                      # Source attribution and usage rights
    ├── robot_gamepad_v3.gprj             # Gowin project
    ├── build.tcl                        # Build script
    ├── sim/                             # Six testbenches, runner, and integrity checker
    └── src/                             # RTL, pin constraints, and timing constraints
```

Each directory in `labs/` contains its own README guide. All labs share the baseline RTL in [`project/src/`](project/src/), taken from `v3_mecanum_joystick_trai_PID/v3`. Six reference testbenches are included in [`project/sim/`](project/sim/README.md). Students extend the tests and modify the relevant modules as required by each lab.

## Software and Hardware Requirements

- **Software:** Gowin EDA with GW5A-25A device support and a compatible Verilog simulator, such as Icarus Verilog or a Gowin simulator.
- **Board:** ACG525 with the `GW5A-LV25UG324C2/I1` device, a 50 MHz system clock, and a compatible programming cable.
- **Peripherals:** A seven-segment display driven through a 74HC595, five line sensors, and a USB gamepad/receiver for the relevant labs.
- **Motors:** Four motors for the Mecanum robot, suitable BTS7960 drivers, and a separate motor supply with current limiting. Connect a common ground according to the verified wiring diagram.

Read the [setup and safety guide](docs/SETUP.md) for wiring checks, pin assignments, and the build procedure before testing the hardware.

## Getting Started

Select **Code → Download ZIP** on GitHub and extract the archive, or clone the repository with Git:

```bash
git clone https://github.com/anhpthe191669-cell/FPGA-Mecanum-Robotic-Labs.git
cd FPGA-Mecanum-Robotic-Labs
```

This repository is public and can be downloaded or cloned without signing in to GitHub.

1. Read [`docs/SETUP.md`](docs/SETUP.md) and prepare the required software, board, and peripherals.
2. Open [`project/robot_gamepad_v3.gprj`](project/robot_gamepad_v3.gprj) in Gowin EDA. Check the target device and the top module, `robot_gamepad_v3_top`.
3. Build the baseline project to verify the toolchain before making changes. Program the board only after a successful build and pinout verification.
4. Start with [Lab 01](labs/Lab01-Counters-and-Timing/README.md), create a testbench, run the required test cases, and record the results.
5. Continue through the remaining labs. Use a separate Git branch or working copy to keep track of the changes for each lab.

See [`project/README.md`](project/README.md) for project details, [`docs/GITHUB_SETUP.md`](docs/GITHUB_SETUP.md) for commit and push instructions, and [`CONTRIBUTING.md`](CONTRIBUTING.md) for contribution guidelines.

## Reports and Assessment

Use the [lab report template](docs/REPORT_TEMPLATE.md) for each lab. Each submission should include:

- Your source code and testbenches.
- Simulation waveforms or photos/videos of hardware tests, as required by the lab.
- A test results table, configuration settings, and the source code version.
- An explanation of the design, answers to the lab questions, and a record of issues resolved.

Suggested grading scheme:

| Criterion | Weight |
|---|---|
| Design meets the requirements and builds/simulates successfully | 40% |
| Test coverage and supporting evidence | 30% |
| Explanation of principles and answers to questions | 20% |
| Source code and report presentation | 10% |

## Safety and Current Limitations

- Never connect motors directly to the FPGA. During initial motor tests, raise the wheels off the work surface and limit the supply current.
- Check the pin assignments in [`robot_gamepad_v3.cst`](project/src/robot_gamepad_v3.cst). Disconnect power before changing any wiring.
- After reset, AUTO is selected but disarmed. KEY1 arms AUTO; KEY2 selects MANUAL. With the default parameters, AUTO searches for approximately 500 ms after line loss and stops after approximately 120 ms of continuous all-sensor detection. A normal line pattern clears the fault automatically and can restart motion.
- BACK/SELECT, loss of controller readiness, and the 250 ms report watchdog inhibit MANUAL drive. For a wireless Xbox 360 receiver, readiness also requires `pad_link`. These controls do not inhibit AUTO. Test USB removal, radio-link loss, and missing reports separately; use an independent motor-power cutoff for emergency stopping.
- The USB-over-GPIO interface is experimental and has not been certified for USB compliance.

## Project Status and Source Attribution

The baseline now uses the supplied `v3_mecanum_joystick_trai_PID/v3` project. The six included module testbenches pass with Icarus Verilog 13.0 after correcting two testbench assumptions. A local joystick-scaling optimization also passes comparison with the original arithmetic implementation. Gowin V1.9.11.01 Education completed synthesis and place-and-route with no setup/hold violations under the supplied constraints; see the [verification notes](project/sim/README.md) for results, scope, and commands. These checks do not validate the complete USB stack, physical wiring, or robot behavior. No hardware measurements or bitstream are included. Students must add evidence from their own tests.

Source attribution and usage information are recorded in [`project/UPSTREAM.md`](project/UPSTREAM.md). No repository-wide license has been selected. The file `project/src/gowin_pll60.v` contains a Gowin copyright notice. Public availability does not grant a license to reuse or redistribute the contents; check the applicable permissions and terms before doing so.

## Documentation Language

The main README, all six lab guides, setup instructions, report template, contribution guidelines, project documentation, and RTL comments are in English. File, module, and signal names follow the original project.
