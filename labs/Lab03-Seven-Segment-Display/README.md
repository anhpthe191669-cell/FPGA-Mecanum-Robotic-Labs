# Lab 03 — FSM and 74HC595 Seven-Segment Display

## Objectives

Trace the shift/latch FSM and understand how multiple digits are driven through a serial shift register.

## Reference Files

- [`project/src/seg7_74hc595.v`](../../project/src/seg7_74hc595.v) — the display driver module.
- [`project/src/robot_gamepad_v4_top.v`](../../project/src/robot_gamepad_v4_top.v) — display integration in the current system.

## Tasks

1. Identify the FSM states and the roles of `DIO`, `SCLK`, and `RCLK`.
2. Display BCD values `0`–`9` from the counter created in Lab 01.
3. Check the shift/latch sequence and digit selection using waveforms or a logic analyzer.
4. Extension: display `00`–`99` or the AUTO/MANUAL mode. If the counter is binary, design or describe a binary-to-BCD conversion block. The driver accepts BCD nibbles and does not automatically convert a multi-digit binary value to BCD.

## Minimum Test Cases

- Reset places the FSM in a defined state.
- Data is shifted before it is latched.
- Digit selection follows the board mapping. Verify active-low segment signals and digit polarity against the RTL comments.
- The display remains stable without selecting unintended digits.

## Deliverables

Submit the FSM diagram, waveforms of the three serial signals, a digit/BCD table, display photos, and a report.

## Questions

Why does serial data need a separate latch signal? What causes ghosting or incorrect digit order?
