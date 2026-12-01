# Lab 04 — Line Sensors and PID Control

## Objectives

Combine five active-low IR line sensors with input filtering, weighted position estimation, integer PID steering, and bounded line-search behavior.

## Reference Files

- [`project/src/debound.v`](../../project/src/debound.v) — input synchronization and filtering.
- [`project/src/line_search.v`](../../project/src/line_search.v) — `seen = ~sensor_out`, PID, and fault timeouts.
- [`project/sim/tb_line_search.v`](../../project/sim/tb_line_search.v) — reference tests with reduced timeout values.

## Tasks

1. Identify bit 0 as the far-left sensor and bit 4 as the far-right sensor. Record the active-low polarity and the weights `-64, -32, 0, +32, +64`.
2. Extend the reference testbench to apply all 32 `seen[4:0]` patterns. For ordinary patterns, calculate the centroid as the sum of active weights divided by the number of active sensors. Reset controller history where an independent comparison is needed.
3. Trace the proportional, integral, and derivative terms, `GAIN_SHIFT`, integral limit, and correction limit. Verify `left_cmd = BASE_DUTY + correction` and `right_cmd = BASE_DUTY - correction`.
4. Verify the PID update divider, remembered search direction, line-loss timeout, and all-sensors-active timeout. At the default 10 kHz control enable and `PID_UPDATE_DIV=10`, the PID updates at 1 kHz.
5. Connect physical sensors only after verifying compatible logic levels and supply voltages. Tune gains gradually with the wheels raised before conducting supervised floor tests.

## Minimum Test Cases

| `seen` | Expected Result |
|---|---|
| `00100` | Zero centroid; equal commands from cleared PID history |
| `00001` | Negative error; right side faster than left to steer left |
| `10000` | Positive error; left side faster than right to steer right |
| `00000` | Search in the remembered direction, then `fault_stop=1` and zero commands |
| `11111` | Equal base commands briefly, then `fault_stop=1` and zero commands |

The outputs are signed left/right PWM counts, rather than one-hot direction flags. Default timeouts are approximately 500 ms of line loss and 120 ms of continuous all-sensor detection. A normal line pattern clears the fault automatically, so motion can restart without another KEY1 press if AUTO remains armed. Also verify integral saturation, correction limits, and that outputs hold between enabled PID updates.

## Deliverables

Submit the extended 32-pattern testbench, centroid/PID calculations, signed command and timeout waveforms, gain settings, and photos of the physical sensors/LEDs.

## Questions

How does the weighted centroid handle multiple active sensors? What do integral limiting and the derivative term change? Why should automatic fault recovery be considered when testing stopping behavior?
