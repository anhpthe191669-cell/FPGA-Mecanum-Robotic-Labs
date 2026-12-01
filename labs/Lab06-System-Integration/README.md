# Lab 06 — AUTO/MANUAL and USB Gamepad Integration

## Objectives

Integrate the line sensors, line-search controller, USB host, mode selection, and four Mecanum drive motors.

## Reference Files

- [`project/src/robot_gamepad_v4_top.v`](../../project/src/robot_gamepad_v4_top.v)
- [`project/src/gamepad_mode_control.v`](../../project/src/gamepad_mode_control.v)
- [`project/src/pad_decode.v`](../../project/src/pad_decode.v), [`usb_input_core.v`](../../project/src/usb_input_core.v), [`usb_host.v`](../../project/src/usb_host.v), [`usb_phy.v`](../../project/src/usb_phy.v)
- [`project/src/line_search.v`](../../project/src/line_search.v), [`motor_4_banh_doc_lap.v`](../../project/src/motor_4_banh_doc_lap.v)

## Tasks

1. Build the baseline project, verify the pin assignments and clocks, then program the board.
2. Test AUTO mode, which is selected by default after reset. Test center/left/right line positions, markers, and line loss.
3. Press KEY2 to select MANUAL. Test all eight directions, neutral, and BACK. KEY1 selects AUTO; if both keys are pressed simultaneously, AUTO has priority.
4. Record the wheel order: M1 front-right, M2 front-left, M3 rear-right, and M4 rear-left. Confirm the Mecanum X roller arrangement.
5. Test USB receiver removal in MANUAL mode using the safety checklist. Never treat this behavior as an emergency stop.

## Minimum Test Scenarios

| Mode | Scenario | RTL Behavior to Verify |
|---|---|---|
| AUTO | Line at center/left/right | Forward/turn commands follow the priority table |
| AUTO | No sensor detects the line | Continue searching in the remembered direction; no automatic stop |
| AUTO | Press BACK or unplug USB | BACK/USB does not inhibit AUTO; use the power cutoff when a stop is needed |
| MANUAL | No direction input | `manual_vector_valid=0`, all four duty values are 0 |
| MANUAL | Forward/backward/sideways/diagonal | Correct wheel combination after applying the reversal mask |
| MANUAL | BACK / loss of `configured` | Manual drive is inhibited after synchronization into the 50 MHz domain |
| Mode keys | KEY1 and KEY2 pressed together | AUTO has priority |

Note: the RTL uses USB `configured` to generate `controller_ready`. Neither `pad_link` nor report freshness is used to inhibit the motors. Radio-link loss may go undetected while the receiver remains connected.

## Deliverables

Submit the build log and tool version, a block diagram, a test-case table with PASS/FAIL results, board photos/videos, a description of actual mapping issues and their fixes, and a final report.

## Questions

Which signals cross clock domains? Why does using a two-stage synchronizer on each bit not guarantee a coherent capture of a multi-bit word?
