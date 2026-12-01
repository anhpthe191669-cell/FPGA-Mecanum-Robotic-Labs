# Lab 04 — Line Sensors and Direction Decoding

## Objectives

Combine five active-low IR line sensors with input filtering and a controller based on priority rules.

## Reference Files

- [`project/src/debound.v`](../../project/src/debound.v) — input synchronization and filtering.
- [`project/src/line_search.v`](../../project/src/line_search.v) — `line_seen = ~sensor_out` and priority rules.

## Tasks

1. Identify bit 0 as the far-left sensor and bit 4 as the far-right sensor. Record the sensor polarity table.
2. Create a testbench that applies all 32 `line_seen[4:0]` patterns.
3. Check the priority conditions from top to bottom: all-on marker, all-off line loss, outer sensors, inner sensors, center, and fallback.
4. Observe how `search_left` retains the search direction after left/right detections.
5. Connect physical sensors only after verifying compatible logic levels and supply voltages.

## Minimum Test Cases

| `line_seen` | Expected Result |
|---|---|
| `11111` | `forward` (marker; continue driving across it) |
| `00000` | `search` in the remembered direction |
| `10000` | `turn_left_strong` |
| `00001` | `turn_right_strong` |
| `00100` | `forward` |

At each update, at most one of the six commands `forward/turn_left/turn_left_strong/turn_right/turn_right_strong/search` may be active. On line loss, the controller continues searching. The current RTL has no timeout that stops the robot.

## Deliverables

Submit the 32-pattern testbench, a one-hot command results table, waveforms, and photos of the physical sensors/LEDs.

## Questions

Why does priority order change the decision when multiple sensors detect the line at the same time?
