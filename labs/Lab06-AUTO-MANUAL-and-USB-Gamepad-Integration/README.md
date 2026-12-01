# Lab 06 — AUTO/MANUAL and USB Gamepad Integration

## Objectives

Integrate PID line following, analog left-stick Mecanum control, coherent USB report transfer between clock domains, mode arming, and four independent motor channels.

## Reference Files

- [`project/src/robot_gamepad_v3_top.v`](../../project/src/robot_gamepad_v3_top.v)
- [`project/src/gamepad_mode_control.v`](../../project/src/gamepad_mode_control.v)
- [`project/src/mecanum_mix.v`](../../project/src/mecanum_mix.v), [`controller_cdc.v`](../../project/src/controller_cdc.v)
- [`project/src/pad_decode.v`](../../project/src/pad_decode.v), [`usb_input_core.v`](../../project/src/usb_input_core.v), [`usb_host.v`](../../project/src/usb_host.v), [`usb_phy.v`](../../project/src/usb_phy.v)
- [`project/src/line_search.v`](../../project/src/line_search.v), [`motor_4_banh_doc_lap.v`](../../project/src/motor_4_banh_doc_lap.v)

## Tasks

1. Build the baseline project, verify the pin assignments and clocks, then program the board.
2. Verify that reset selects AUTO but leaves motors disarmed. Press KEY1 to arm AUTO, then test center/left/right line positions, short markers, persistent all-sensor detection, and line loss.
3. Press KEY2 to select MANUAL. Test left-stick forward/backward, sideways, and diagonal motion at several amplitudes. Test D-pad left/right or X/B rotation, D-pad up/down or Y/A forward/backward overrides, neutral, and BACK. Combine translation with rotation. KEY1 selects/arms AUTO and has priority if both keys are pressed.
4. Record the wheel order: M1 front-right, M2 front-left, M3 rear-right, and M4 rear-left. Confirm the Mecanum X roller arrangement.
5. Test USB receiver removal, handset radio-link loss, and missing decoded reports separately in MANUAL. Verify the 250 ms default watchdog and repeat with a reduced timeout in simulation. Use an independent motor-power cutoff throughout hardware tests.
6. Trace the request/acknowledge handshake in `controller_cdc`, which transfers the complete digital/axis/BACK payload from 60 MHz to 50 MHz. Explain why intermediate reports can be dropped while a transfer is busy.

## Minimum Test Scenarios

| Mode | Scenario | RTL Behavior to Verify |
|---|---|---|
| Reset | No mode key pressed | AUTO selected, `auto_armed=0`, motors inhibited |
| AUTO | KEY1, then line at center/left/right | Signed left/right commands follow the weighted PID calculation |
| AUTO | No sensor detects the line | Search in the remembered direction, then stop after approximately 500 ms |
| AUTO | All sensors detect the line continuously | Base commands briefly, then stop after approximately 120 ms |
| AUTO | Normal line pattern returns after a fault | Fault clears automatically; motion may resume while AUTO remains armed |
| AUTO | Press BACK or unplug USB | BACK/USB does not inhibit AUTO; use the power cutoff when a stop is needed |
| MANUAL | Fresh neutral report | Wheel command targets are zero; driver ramps settle to zero |
| MANUAL | Left-stick translation / D-pad rotation | Correct signed wheel commands, clipping, ramps, and reversal mask |
| MANUAL | BACK / loss of readiness / stale reports | Manual enable is inhibited; output gating stops PWM without waiting for a ramp |
| Mode keys | KEY1 and KEY2 pressed together | AUTO has priority |

Readiness is `configured && ((dev_type != 4) || pad_link)`. The report watchdog is refreshed by decoded controller updates after the CDC transfer. These mechanisms require testing with each actual receiver; the module tests do not establish USB compliance or complete radio-disconnection behavior. Fresh reports can re-enable MANUAL automatically after a timeout.

For X-arranged wheels, the mixer uses `M1=F-S-R`, `M2=F+S+R`, `M3=F+S-R`, and `M4=F-S+R`, with each result clamped independently. The default analog maxima differ (`F=80`, `S=75`), so equal stick-axis deflections do not produce exactly equal forward/strafe requests. Exact diagonal wheel cancellation requires equal scaled requests. All commands are PWM counts, not percentages.

## Deliverables

Submit the build log and tool version, a block diagram with both clock domains, a test-case table with PASS/FAIL results, report-timeout and mode-arming waveforms, board photos/videos, a description of actual mapping issues and their fixes, and a final report.

## Questions

Which signals cross clock domains? Why does using a two-stage synchronizer on each bit not guarantee a coherent capture of a multi-bit word?
