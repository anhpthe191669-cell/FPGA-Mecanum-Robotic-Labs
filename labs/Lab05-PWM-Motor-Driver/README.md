# Lab 05 — PWM and Motor Drivers

## Objectives

Understand 8-bit PWM, duty thresholds, RPWM/LPWM selection, and safe use of the enable input to disable the outputs.

## Reference Files

- [`project/src/motor_4_banh_doc_lap.v`](../../project/src/motor_4_banh_doc_lap.v) — four PWM outputs and the direction mask.
- Pinout: [`project/src/robot_gamepad_v4.cst`](../../project/src/robot_gamepad_v4.cst).

## Tasks

1. Calculate the PWM frequency for a 50 MHz clock, a requested frequency of 20 kHz, and an 8-bit counter.
2. Simulate duty values 0, 64, 128, 192, and 255. Measure how many counter steps are high in each PWM period.
3. Verify that `enable=0` makes the PWM logic inactive when `TLP_INVERT=0`.
4. Start with one motor connected through its driver, raise the wheel off the work surface, and limit the supply current. Confirm rotation direction and stopping behavior before expanding the test.

## Reference Values

With `PWM_DIVIDER=10`, the frequency calculated from the RTL is `50 MHz/(10×256)=19,531.25 Hz`. The comparison is `pwm_counter < duty`, so the duty fraction is `d/256`; a value of 255 is not 100%. These are calculated RTL values. Measure the actual signals at the FPGA and driver inputs.

## Minimum Test Cases

- Duty 0: no active PWM logic pulses.
- Duty 128: the output is active for 128 of the 256 counter steps per period.
- `enable=0`: RPWM/LPWM remain inactive with the default polarity configuration.
- The two directions for a motor are never active simultaneously.
- Record the pin polarity, reversal mask, and actual driver characteristics separately.

## Warnings

Do not connect a motor directly to the FPGA. Do not reverse a rotating motor without a safe stopping procedure. The current RTL has no acceleration ramp or inserted dead time for direction changes. Logic signals do not replace a physical power cutoff switch.

## Deliverables

Submit waveforms and duty calculations, PWM measurement images, the actual wiring diagram, a direction table for each wheel, photos of no-load tests, and a report.
