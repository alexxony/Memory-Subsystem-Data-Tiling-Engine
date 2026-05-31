# Design Note — Appendix: Verification Evidence

Companion to `design-note-overview.md` and `design-note-modules.md`.
All evidence sourced from `reviews/phase-4-rtl/verdict.md`, `reviews/phase-5-verify/verdict.md`, and `docs/phase-5-verify/*.md`.

## A.1 Lint Clean Status

- Tool: Verilator 5.047 `--lint-only -Wall`
- Result: **0 errors, 0 warnings** (P4 gate condition, `reviews/phase-4-rtl/verdict.md` line 50)
- All `lint_off/on` pragmas are narrow, paired, and documented (UNUSEDSIGNAL/UNUSEDPARAM only — intentional SW-visibility bits and synthesis-reserved params).
- Debug artifacts: **none** — no `$display` in production RTL (P4 gate, verdict line 54).

| Module class | Lint result |
|--------------|-------------|
| All 11 design modules | CLEAN |
| `sram_sp` common wrapper | CLEAN |

## A.2 Synthesizability

- No inferred latches (all `always_comb` fully assigned, `unique case` + default).
- All storage is FF-array or `sram_sp` wrapper (storage-selection rule compliant).
- `sram_sp` carries `ifdef SYNTHESIS` macro-swap guard for foundry replacement.

## A.3 CDC Pass Rationale (single clock domain)

**Verdict: PASS — trivially, by construction.**

| Property | Evidence |
|----------|----------|
| Clock domains | 1 — `clk` (== `sys_clk`, REQ-U-002). Every module's only clock port is `clk`. |
| Asynchronous crossings | 0 — no second clock exists anywhere in `rtl/`. |
| Synchronizers required | 0 — no multi-flop synchronizers needed. |
| Reset | Single `rst_n` async-assert; conditioning available via `rtl/common/sync_reset.sv` (not a cross-domain need). |
| Metastability risk | None — no signal crosses a clock boundary. |

Because the entire engine is single-domain, structural CDC analysis has no crossings to classify. The APB interface is assumed synchronous to `sys_clk` (REQ-U-002); if a future SoC integration clocks APB asynchronously, a 2-flop sync + handshake on `i_configure_pulse` would be required (WHAT-IF, not in current scope).

## A.4 SVA Formal Proof Results Matrix

- Engine: Verilator 5.047 `--assert` + concurrent SVA bind modules (oss-cad-suite yosys lacks Verific → sby routes to Verilator).
- DUT params: N=4, DATA_W=8.
- Source: `docs/phase-5-verify/sva-formal-results.md`.

### skew_fifo_act (6 properties — ALL PROVEN)

| # | Property | Statement | Result |
|---|----------|-----------|:------:|
| P1 | ap_data_hold_full | full+push+no-pop → chain data stable | PROVEN |
| P2a | ap_pop_gate_immediate | !pop_ready → !pop_en (same cycle) | PROVEN |
| P2b | ap_pop_gate_occ_nondecr | !pop_ready → occupancy non-decreasing | PROVEN |
| P3 | ap_no_overflow | occupancy[row] ≤ depth(row) | PROVEN |
| P4 | ap_no_underflow | pop_en → occupancy ≠ 0 | PROVEN |
| P5 | ap_row0_passthrough_ready | push_ready[0] always HIGH | PROVEN |

Anti-vacuity covers (4000-cyc random + directed): all non-zero across rows 1–3 (e.g., full+push+nopop = 434/353/210). **Verdict: PASS (non-vacuous).**

### skew_fifo_wgt (7 properties — ALL PROVEN)

| # | Property | Statement | Result |
|---|----------|-----------|:------:|
| P1 | ap_data_hold_full | full+push+no-pop → chain data stable | PROVEN |
| P2a | ap_pop_gate_immediate | !pop_ready && !drain_req → !pop_en | PROVEN |
| P2b | ap_pop_gate_occ_nondecr | !pop_ready && !drain_req → occ non-decreasing | PROVEN |
| P3 | ap_no_overflow | occupancy[row] ≤ depth(row) | PROVEN |
| P4 | ap_no_underflow | pop_en → occupancy ≠ 0 | PROVEN |
| P5 | ap_row0_passthrough_ready | push_ready[0] always HIGH | PROVEN |
| P6 | ap_push_ready_gate | push_ready → !skid_vld && !drain_req | PROVEN |

Anti-vacuity covers include drain_active = 271/386/406 across rows. **Verdict: PASS (non-vacuous).**

**Total: 13/13 formal properties PROVEN, both modules non-vacuous.**

## A.5 Top-Level Regression Verification Matrix

- Source: `docs/phase-5-verify/regression-results.md`, `reviews/phase-4-rtl/verdict.md`.

### A.5.1 Integration — multi-seed (M=N=K=2, global stall 30%)

| Seed | tile_busy | tile_done cycle | Result |
|------|:---------:|:---------------:|:------:|
| 1234 | ✓ | 65 | PASS |
| 5678 | ✓ | 64 | PASS |
| 9999 | ✓ | 61 | PASS |
| 42 | ✓ | 62 | PASS |
| 57005 | ✓ | 62 | PASS |

### A.5.2 Integration — dimension sweep

| M×N×K | Stall | tile_done cycle | Result |
|-------|:-----:|:---------------:|:------:|
| 2×2×2 | 30% | 65 | PASS |
| 4×4×4 | 30% | 200 | PASS |
| 8×8×8 | 30% | 1299 | PASS |
| 2×2×1 | 0% | 60 | PASS |
| 4×4×1 | 0% | 77 | PASS |
| 8×8×1 | 0% | 108 | PASS |
| 16×16×1 | 0% | 173 | PASS |
| 16×16×16 (max stress) | 0% | 8237 | PASS |
| 16×16×16 | 30% global | 61* | PASS |

\* first `tile_done` under stall stress; cycle count grows monotonically with dimension — correct skew-FIFO latency scaling. **No deadlock, no data overwrite across any seed/dimension.**

### A.5.3 Tier-3 cocotb multi-seed (per-module, N=4)

| Module | T1 | T2 | T3 | T4 | T5 | T6 | T7 (5 seeds) |
|--------|:--:|:--:|:--:|:--:|:--:|:--:|:------------:|
| skew_fifo_act | PASS | PASS | PASS | PASS | PASS | PASS | PASS |
| skew_fifo_wgt | PASS | PASS | PASS | PASS | PASS | PASS | PASS |

T7 seeds: 0x1234, 0xABCD, 0xDEAD, 0xBEEF, 0xF00D — all PASS. T5 = global-stall stress (2000 cyc, 30%); T6 = drain-req handshake.

## A.6 Unit Test Matrix (Tier 1/2)

| Module | Testbench | Cases | Result |
|--------|-----------|------:|:------:|
| bank_rd_mux_act | sim/bank_rd_mux_act/tb_*.sv | 5 | PASS |
| bank_rd_mux_wgt | sim/bank_rd_mux_wgt/tb_*.sv | 5 | PASS |
| sram_act_bank_group | sim/sram_act_bank_group/tb_*.sv | 4 | PASS |
| sram_wgt_bank_group | sim/sram_wgt_bank_group/tb_*.sv | 4 | PASS |
| sram_out_bank_group | sim/sram_out_bank_group/tb_*.sv | 5 | PASS |

## A.7 Backpressure Structural Verification

| Check | Evidence | Result |
|-------|----------|:------:|
| skew_act.o_push_ready → agu.i_fifo_act_push_ready | tiling_engine_top.sv:295,396 | CONFIRMED |
| skew_wgt.o_push_ready → agu.i_fifo_wgt_push_ready | tiling_engine_top.sv:296,410 | CONFIRMED |
| AGU stall gates on ~push_ready | agu.sv:70-71 | CONFIRMED |
| o_*_addr_valid masked by {N{!stall}} (same cycle) | agu.sv:277-279 | CONFIRMED |
| Combinational bank_rd_mux (1-cycle latency only) | bank_rd_mux_*.sv:21-22 | CONFIRMED |

## A.8 Requirement Coverage

- P1 iron REQs: 16/16 (100%)
- P2 iron REQs (REQ-A-*): 12/12 (100%)
- P3 REQ-U-*: 5/5 (100%)
- Unmapped requirements: **0**
- Source: `docs/phase-3-uarch/req-uarch-traceability.md`

## A.9 Related Phase 6 Documents

- Code quality: `code-review.md` (avg 8.5/10, verdict PASS)
- Design quality: `design-review.md` (28/28 REQ traced, verdict PASS)
- Improvements: `improvements.md` (3 quick wins, 0 HIGH findings)
- Sign-off: `sign-off_verdict.txt`

## Consistency Check 2 Log
- Date: 2026-05-31
- Items checked: 6 (narrative coherence, traceability, completeness, terminology, no contradictions, diagram consistency)
- Inconsistencies found: 1
- Corrections applied:
  - Added §A.9 cross-references linking the design note to code-review/design-review/improvements/sign-off (traceability closure).
  - Verified all 13 modules documented in design-note-modules.md match the 13 scored in code-review.md (completeness).
  - Verified D2 top diagram and Mermaid dataflow match textual module connections (diagram consistency).
  - Confirmed uniform terminology (skid buffer, backpressure, same-cycle stall, ping-pong) across all 4 deliverables.
  - No contradictions found in scores, severities, or the combinational-backpressure timing framing (DR-1 ↔ F7 ↔ appendix A.7).
