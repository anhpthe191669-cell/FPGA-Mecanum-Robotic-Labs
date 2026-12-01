# Reference Simulation Tests

The testbenches in this directory come from the supplied `v3_mecanum_joystick_trai_PID/v3` project. RTL remains Verilog-2001; the testbenches use SystemVerilog features such as `$fatal`, so the runner selects `-g2012`.

## Run the Checks

From the repository root, with Python 3 and Icarus Verilog (`iverilog` and `vvp`) on your PATH:

```bash
python project/sim/check_project.py
bash project/sim/run_iverilog.sh
```

On Windows, run the second command in Git Bash, or invoke Bash from PowerShell after configuring the simulator PATH. The runner creates temporary simulation binaries and removes them on exit. The integrity checker only checks source/project consistency and packaging; it is not a Verilog compiler or timing checker.

## Recorded Module Results

All six tests passed with Icarus Verilog 13.0 on Windows during the V3 baseline migration on December 1, 2026.

| Testbench | Checks |
|---|---|
| `tb_line_search.v` | Center/left/right steering, search, line-loss and all-sensor timeouts, and recovery |
| `tb_mecanum_mix.v` | Translation, rotation, diagonal combinations, and output saturation |
| `tb_motor_driver.v` | Independent wheel ramps, reversal through zero, and disable gating |
| `tb_gamepad_mode_control.v` | Disarmed reset, all 256 signed axis values, strafe/diagonal mixing, digital rotation, BACK, watchdog, and AUTO arming |
| `tb_controller_cdc.v` | Coherent payload transfer between different source/destination clocks |
| `tb_pad_decode.v` | HID analog decoding, digital/analog separation, and rejection of short HID reports |

Two testbench assumptions were corrected during import. `tb_mecanum_mix.v` now drives its initial inputs after simulation starts so the combinational logic receives an input event. `tb_gamepad_mode_control.v` now accounts for the unequal default forward/strafe gains (80/75), and separately checks an equal scaled request that produces exact diagonal cancellation. It also checks both scaler outputs for all 256 signed axis inputs against the arithmetic specification.

## Joystick Timing Fix

The first Gowin build of the supplied arithmetic scaler completed synthesis and place-and-route, but failed the 50 MHz setup requirement: reported `clk` Fmax was 30.050 MHz, worst setup slack was -13.278 ns, and 40 endpoints violated setup. The critical path ran from the received joystick data through command processing into the motor ramp registers.

`gamepad_mode_control.v` now evaluates the original parameterized `scale_axis` function at elaboration into two 256-entry constant lookup tables. This removes runtime integer division from the command path without adding a clock cycle. ROM indices use unsigned axis bit patterns, including negative input values.

During migration, a separate differential simulation compared the original and lookup implementations for all 256 X values, 256 Y values, and 16 digital button combinations: **1,048,576 combinations passed** with default scaling parameters. Additional comparisons checked BACK, invalid axes, and loss of readiness. That migration-only differential bench is not part of the six-test runner; the permanent mode-control bench retains exhaustive single-axis scaling checks. Other parameter configurations require their own verification.

## Gowin Build Verification

On December 1, 2026, Gowin V1.9.11.01 Education (64-bit) completed `gw_sh build.tcl` for `GW5A-LV25UG324C2/I1`: synthesis, place-and-route, timing analysis, and bitstream generation all completed in a separate temporary verification copy.

| Final timing result | `clk` | `clk60` |
|---|---|---|
| Required frequency | 50.000 MHz | 59.999 MHz (16.667 ns) |
| Reported Fmax | 61.130 MHz | 90.252 MHz |
| Setup violated endpoints | 0 | 0 |
| Hold violated endpoints | 0 | 0 |
| Setup/hold total negative slack | 0.000 ns | 0.000 ns |

These results apply to the supplied SDC and default parameters. They do not constitute a full review of external I/O timing or CDC constraints. Synthesis still emits width-truncation warnings and an undriven `txbuf[12][7]` warning in the inherited USB host. Review those messages and extend protocol/parameter coverage before relying on a new hardware configuration. Generated reports and bitstreams are not included in the repository, and no FPGA programming or physical robot tests were performed during this migration.

The integrity checker permits ordinary generated outputs under the ignored `project/impl/` directory, so it can also run after a local Gowin build. It rejects generated binaries accidentally placed in `src/` or `sim/`.

The suite is a starting point. It does not cover every sensor pattern, parameter combination, gamepad protocol, USB transaction, reset sequence, complete top-level behavior, or physical motor/receiver condition. Module simulation alone does not establish timing closure, USB compliance, or safe hardware behavior. Extend coverage as required by each lab and record results from actual board tests separately.
