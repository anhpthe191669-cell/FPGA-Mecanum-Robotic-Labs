# Lab 02 — Input Synchronization and Stability Filtering

## Objectives

Synchronize asynchronous inputs into the 50 MHz clock domain and reject changes shorter than the required stability interval.

## Reference Files

- [`project/src/debound.v`](../../project/src/debound.v) — `sensor_filter`, a five-channel active-low sensor filter.

## Tasks

1. Draw the signal path `sensor_in -> sync1 -> sync2 -> candidate -> sensor_out`.
2. Simulate a glitch shorter than `FILTER_CYCLES`, a stable transition, and repeated glitches.
3. Measure latency in clock cycles using small simulation parameters. Estimate the latency at 50 MHz for `FILTER_CYCLES=2,500`.
4. Extension: write a separate KEY input filter that generates one event per press. Do not assume that the existing sensor filter already provides button debouncing or a one-shot pulse.

## Minimum Test Cases

- Reset initializes the active-low sensor state to "no line detected."
- Short changes do not update the filtered output.
- A change that remains stable for the required number of cycles is accepted.
- Verify that `ready` is driven by a fixed startup counter, rather than continuously reporting whether all inputs are stable.

## Deliverables

Submit a testbench and waveforms for glitches and stable transitions, an explanation of the latency in clock cycles, and your report answers.

## Questions

What two different problems do the two flip-flop stages and the stability counter address? Why can simulation not prove that metastability has been completely eliminated?
