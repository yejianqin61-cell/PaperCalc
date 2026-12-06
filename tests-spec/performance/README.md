# FormulaValidator local benchmark

Run `scripts/benchmark-formula-validator.sh` with `swiftc` on `PATH`. It builds the core with `-O`, warms each case ten times, and reports p50/p95/p99/max validation time. Scenario construction and compilation are excluded. No timing threshold is enforced because shared runners and devices differ.

Observed 2026-12-06 in this Linux x86_64 workspace, Swift 6.0.3, AMD EPYC 9V45, optimized build:

| Scenario | Iterations | p50 ms | p95 ms | p99 ms | max ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ordinary 5-node formula | 1000 | 0.000300 | 0.000311 | 0.000311 | 0.001052 |
| Wide 3999-node formula | 100 | 0.070016 | 0.089715 | 0.102164 | 0.128494 |
| 500 radian tangent expressions | 100 | 1.175151 | 1.275271 | 1.332818 | 1.405558 |
| Depth-limit rejection | 300 | 0.004758 | 0.004797 | 0.004827 | 0.017887 |

These are local observations of the validator only, not iPhone measurements or proof of the project's device, UI, or end-to-end latency requirements.
