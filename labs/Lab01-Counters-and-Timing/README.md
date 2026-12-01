# Lab 01 — Counters and Timing

## Objectives

Understand the 50 MHz system clock, synchronous/asynchronous reset as implemented by the design, counters, and a `clock-enable` pulse that is exactly one clock cycle wide.

## Reference Files

- [`project/src/clk.v`](../../project/src/clk.v) — the `clk_tick_gen` module.
- [`project/src/robot_gamepad_v3_top.v`](../../project/src/robot_gamepad_v3_top.v) — the 10 kHz control enable; `line_search` divides it by ten for 1 kHz PID updates.

## Tasks

1. Read `clk_tick_gen`. Explain `DIVIDER` and why `tick_5k` is a clock enable rather than a new clock.
2. Create a testbench with small parameter values to check reset, the tick interval, and its one-cycle pulse width.
3. Create a decimal counter from 0 to 9 that updates exactly once per tick.
4. Program the board and connect an LED according to the verified pin constraints. If the tick rate is difficult to observe, temporarily adjust the parameters in your lab copy while keeping the physical clock unchanged.

## Minimum Test Cases

- Reset holds the counter in its initial state.
- A tick occurs after the exact number of clock cycles specified by the divider.
- The tick does not remain high for multiple consecutive clock cycles.
- The counter follows `0,1,...,9,0` and does not increment on cycles without a tick.

## Deliverables

Submit the RTL, testbench, waveforms showing `clk/rst_n/tick/counter`, an LED photo, and a report using the [report template](../../docs/REPORT_TEMPLATE.md).

## Questions

Why is using a clock enable generally safer and easier to control than generating a clock with combinational logic?
