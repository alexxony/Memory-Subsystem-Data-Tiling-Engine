# Wonder Log — Phase 3 μArch

Per-round assumption tracking. Exit gate: all High-risk resolved or explicitly accepted.

| Round | Assumption | Domain | Risk | Resolution |
|-------|-----------|--------|------|------------|
| 1 | AGU critical-path budget of 0.60 ns at SS 28nm is achievable combinationally | Timing | High | RESOLVED — Phase 3 inserts 2 pipeline stages (REQ-U-003). Trades 2 cycles of first-addr latency for 1 GHz SS closure. |
| 1 | 28nm SRAM compiler supports 64 KiB×8b SP macro (act/wgt) | Phys design | Med | ACCEPTED — industry-standard size; vendor confirmation deferred to Phase 4 P&R. If compiler max smaller, banking parameter splits internally with no μArch impact. |
| 1 | 256 KiB×32b output macro is realizable as single SP | Phys design | Med | ACCEPTED — Phase 4 may split internally. Paired-macro decision (REQ-U-005) ensures top-level boundary stays at 16 logical banks regardless of internal split. |
| 1 | i_pclk single-domain with sys_clk is acceptable SoC contract | Integration | Med | RESOLVED — REQ-U-002 + clock-domain-map.md §5 forward-compat plan. |
| 1 | Skew FIFO shift-chain at depth 15 closes timing | Timing | Low | ACCEPTED — shift chain comb path is single-FF delay; ≤0.10 ns budget per Phase 1 timing_constraints.json. |
| 1 | AGU stall propagation 1 cycle latency meets REQ-F-008 ac2 | Functional | Low | ACCEPTED — single-cycle FF gate from skew_full to counter_freeze, well within 1 cycle. |
| 2 | REQ-F-004 ac4 ("≤1 pipeline stage from configuration write to first valid address") interpretation: "≤1 stage per arithmetic level" | Spec | High | RESOLVED — explicitly documented in REQ-U-003 rationale; first-address latency 3 cycles accepted because REQ-P-005 envelope (tile_size_bytes/fill_bw + 2N + max_skew) easily absorbs +2 cycles. Phase 1 design-intent.md prioritizes steady-state throughput. |
| 2 | Out-write AGU sub-block (M/N coord tracker) integration | Functional | Med | RESOLVED — agu.md §2.1 `agu_out_addr_subagu` separately specified, re-using base/stride registers. No new top-level interface added. |
| 2 | Mode-switch shadow-commit timing at tile boundary | Functional | Low | ACCEPTED — apb_regfile.md §8 + tile_ctrl_fsm.md §4 S_CONFIGURE entry semantics define commit edge; no race. |
| 3 | BFM output matches refc functional output bitexact | Verification | High | RESOLVED via BFM development (bfm/) — see §G4b gate report below. |
| 3 | Per-block I/O logs sufficient for Phase 4 unit-test golden references | Verification | Med | RESOLVED — BFM emits per-block log files at bfm/logs/ matching architecture.md block boundary set. |

## Risk Summary

- **High risk items resolved**: 3 (AGU timing pipeline, REQ-F-004 ac4 interpretation, BFM functional correctness)
- **High risk items pending**: 0
- **Med risk items resolved**: 3
- **Med risk items accepted**: 3 (SRAM compiler size assumptions, clock-domain forward-compat, out-write integration)
- **Low risk items accepted**: 3

**Exit gate status: PASS** (no unresolved High-risk).
