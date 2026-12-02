# Recorded benchmark notes

Dated performance records for mirai. `dev/bench/mirai-bench.R` runs the
canonical rows against an installed copy of the checkout; install the checkout
before running it. Nothing here is asserted against — runner timing is too
variable for thresholds.

Two parts: the best-known table below is the headline — swap a row's value in
only when a run beats it, with the date of that measurement (lower is better on
latency rows, higher on the burst rate row) — and the dated run log at the
bottom records each run's context. Append new dated outcomes at the bottom of
the log; update the table only on a new best. Keep results from different hosts
and operating systems in separate log entries, and do not compare absolute
values across them as regressions.

Log entries follow one format:

```
## YYYY-MM-DD — <what changed or what was run> [(<commit>[, ...])]

<1-4 sentences: the run's purpose, host, OS/kernel, package versions, and any
caveat needed to interpret the numbers.>

Results: best values, or a reference to the best-known table.
Status: <suite/lint state when recorded> — omit when nothing was run.
```

The canonical suite uses `nanonext::mclock()` and best-of-3 wall-clock timings
after warm-up. Sequential round trips evaluate `1L` 2,000 times on one daemon;
bursts submit and then collect 10,000 such tasks on one daemon; maps apply
`function(v) v + 1` to 10,000 numeric elements on four daemons. Payload rows
identity-round-trip numeric vectors of 8,000, 800,000 and 8,000,000 bytes 1,000,
200 and 30 times respectively on one daemon. Every row runs with
`dispatcher = TRUE` and `FALSE`. Payloads are constructed and correctness is
checked outside the timed loops.

## Best-known results

The canonical mirai suite, best recorded value per row. One-off probes and A/B
isolations stay in the log. Best-known rows are host-specific: add a separate
table for a new host or platform rather than replacing values across hosts.

### Apple M4 Pro — macOS arm64, bare metal

Best across the dated four-pass experiments below, each pass itself best-of-3.
The measured column identifies the experiment and pass.

| row | best | measured |
|---|---|---|
| sequential rt, dispatcher | 93.0 us/rt | 2026-12-02 (phase 1, run 3) |
| sequential rt, direct | 63.0 us/rt | 2026-12-02 (phase 1, run 4) |
| burst, dispatcher | 13,661.2 tasks/s | 2026-12-02 (phase 1, run 4) |
| burst, direct | 21,141.6 tasks/s | 2026-12-02 (phase 1, run 3) |
| map trivial f, dispatcher | 44.1 us/elt | 2026-12-02 (phase 1, run 3) |
| map trivial f, direct | 41.9 us/elt | 2026-12-02 (phase 0, run 2) |
| payload 8,000 B, dispatcher | 101.0 us/rt | 2026-12-02 (phase 1, run 1) |
| payload 8,000 B, direct | 67.0 us/rt | 2026-12-02 (phase 0, run 4) |
| payload 800,000 B, dispatcher | 1,835.0 us/rt | 2026-12-02 (phase 1, run 4) |
| payload 800,000 B, direct | 1,615.0 us/rt | 2026-12-02 (phase 0, run 4) |
| payload 8,000,000 B, dispatcher | 17,400.0 us/rt | 2026-12-02 (phase 0, run 4) |
| payload 8,000,000 B, direct | 17,333.3 us/rt | 2026-12-02 (phase 0, run 4) |

## Run log

Dated outcome records, oldest first — the source of truth for the table above.
Append new dated outcomes at the bottom.

## 2026-12-02 — phase 0 harness, four bare-metal macOS runs (9bfb199e)

Four sequential passes using mirai 2.7.4.9000 (9bfb199e plus the phase 0
harness) and nanonext 1.10.4 under R 4.6.2. The host was a 14-core Apple M4 Pro
with 48 GiB RAM running macOS on Darwin 27.2.0 arm64. The benchmark ran directly
on the host, without a container, using an isolated R library for the current
checkout. Only the best value across all four passes is retained in the table
above.

Status: all four passes and every roundtrip correctness check passed.

## 2026-12-02 — phase 1 NNG task-thread cap, four bare-metal macOS runs (0f2872ce, 0857d27c3)

Four sequential passes using mirai 2.7.4.9000 (0f2872ce plus the nanonext
GitHub remote metadata) and nanonext 1.10.4.9000 (0857d27c3) under R 4.6.2.
The host was a 14-core Apple M4 Pro with 48 GiB RAM running macOS on Darwin
27.2.0 arm64. The benchmark ran directly on the host, without a container,
using installed checkouts in the user R library and a bundled nanonext build.
Only the best value across all four passes is retained in the table above.

Results: new bests in 7 of 12 rows, including dispatcher burst at 13,661.2
tasks/s and dispatcher map at 44.1 us/elt; the other rows retain phase 0 values.
Status: all four passes and every roundtrip correctness check passed.
