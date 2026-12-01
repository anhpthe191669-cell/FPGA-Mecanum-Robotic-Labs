# Lab 05 — PWM and Motor Drivers

## Objectives

Understand four signed wheel commands, 8-bit PWM, per-wheel calibration, acceleration ramps, reversal through zero, and output inhibition through the enable input.

## Reference Files

- [`project/src/motor_4_banh_doc_lap.v`](../../project/src/motor_4_banh_doc_lap.v) — `motor_driver`, with four independent RPWM/LPWM pairs.
- [`project/sim/tb_motor_driver.v`](../../project/sim/tb_motor_driver.v) — reference ramp, reversal, and disable tests.
- Pinout: [`project/src/robot_gamepad_v3.cst`](../../project/src/robot_gamepad_v3.cst).

## Tasks

1. Calculate the PWM frequency for a 50 MHz clock, a requested frequency of 20 kHz, and an 8-bit counter.
2. Simulate signed commands `0`, `+32`, `+64`, `+100`, `-32`, and `-100`. Wait for each ramp to settle before measuring PWM. Verify that commands beyond the default `MAX_DUTY=100` are clamped after gain calibration.
3. Give all four wheels different commands and verify independent targets and ramps. With unity gains of 128, a 1 kHz ramp, and `RAMP_STEP=2`, calculate the time needed to reach a target.
4. Reverse a nonzero command and verify a zero-duty interval before the opposite direction becomes active. Assert `enable=0` during active PWM and check output inhibition with both values of `TLP_INVERT`.
5. Start with one motor connected through its driver, raise the wheel off the work surface, and limit the supply current. Confirm rotation direction and stopping behavior before expanding the test.

## Reference Values

With `PWM_DIVIDER=10`, the frequency calculated from the RTL is `50 MHz/(10×256)=19,531.25 Hz`. The comparison is `pwm_counter < abs(current)`, so duty is expressed in counts out of 256, not percent. The default limit of 100 corresponds to `100/256=39.0625%`; a settled magnitude of 64 corresponds to 25%. With the default ramp, going from 0 to 100 takes 50 ramp updates, approximately 50 ms. These are calculated RTL values. Measure actual signals at the FPGA and driver inputs.

## Minimum Test Cases

- Command 0: the ramp reaches zero and active PWM pulses cease.
- Settled magnitude 64: the selected output is active for 64 of the 256 counter steps per period.
- Independent channels and positive/negative clamping respect `MAX_DUTY` and the per-wheel gains.
- Reversal passes through zero, including a remaining magnitude smaller than `RAMP_STEP`.
- `enable=0`: all RPWM/LPWM signals take their inactive levels immediately through the output gate; ramp state clears on the next clock.
- The two directions for a motor are never active simultaneously.
- Record the pin polarity, reversal mask, and actual driver characteristics separately.

## Warnings

Do not connect a motor directly to the FPGA. The RTL ramps commands and inserts a zero-duty interval on reversal, but it does not sense motor current or prove the wheel has stopped mechanically. Releasing the joystick ramps down; disabling the driver inhibits PWM directly. Verify driver timing and polarity, and use a physical power cutoff switch.

## Deliverables

Submit waveforms and duty calculations, PWM measurement images, the actual wiring diagram, a direction table for each wheel, photos of no-load tests, and a report.
