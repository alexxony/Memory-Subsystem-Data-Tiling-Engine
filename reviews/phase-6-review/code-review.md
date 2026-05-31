# Phase 6 Code Quality Review

- Date: 2026-05-31
- Reviewer: Phase 6 Code Quality Reviewer
- Upper Spec: `.claude/rules/rtl-coding-conventions.md` (IEEE 1800-2009), `docs/phase-3-uarch/*.md`
- Scope: all synthesizable RTL under `rtl/` (11 design modules + `sram_sp` common wrapper)
- **verdict: PASS**

## Scoring Scale (canonical, shared with design-review.md)

Each module scored 1–10 on 5 dimensions. Anchor points:
- **10** = exemplary, zero findings, reference-quality
- **8–9** = production-clean, only stylistic nits
- **6–7** = sound, minor maintainability gaps
- **4–5** = functional but notable debt
- **1–3** = blocking defect

Severity labels (shared canonical taxonomy): **HIGH** (functional/synthesis risk), **MEDIUM** (maintainability/clarity), **LOW** (cosmetic).

## Per-Module Scorecard

| Module | Correct | Synth | Style | Maint | Test | Avg |
|--------|:------:|:----:|:----:|:----:|:----:|:---:|
| `agu` | 9 | 9 | 8 | 7 | 8 | **8.2** |
| `skew_fifo_act` | 9 | 9 | 8 | 7 | 9 | **8.4** |
| `skew_fifo_wgt` | 9 | 9 | 8 | 7 | 9 | **8.4** |
| `tile_ctrl_fsm` | 9 | 9 | 9 | 8 | 8 | **8.6** |
| `apb_regfile` | 8 | 9 | 8 | 7 | 7 | **7.8** |
| `tiling_engine_top` | 9 | 9 | 8 | 7 | 8 | **8.2** |
| `sram_act_bank_group` | 9 | 9 | 9 | 8 | 8 | **8.6** |
| `sram_wgt_bank_group` | 9 | 9 | 9 | 8 | 8 | **8.6** |
| `sram_out_bank_group` | 9 | 9 | 9 | 7 | 8 | **8.4** |
| `bank_rd_mux_act` | 10 | 10 | 9 | 9 | 8 | **9.2** |
| `bank_rd_mux_wgt` | 10 | 10 | 9 | 9 | 8 | **9.2** |
| `buffer_toggle` | 10 | 10 | 9 | 9 | 8 | **9.2** |
| `sram_sp` (common) | 9 | 8 | 9 | 9 | 7 | **8.4** |

**Project code-quality average: 8.5 / 10**
Worst modules (focus areas): `apb_regfile` (7.8), then `agu` / `tiling_engine_top` (8.2).

## Cross-Module Consistency Assessment

| Dimension | Finding |
|-----------|---------|
| Port prefix (`i_`/`o_`) | CONSISTENT — all ports comply; `clk`/`rst_n` exceptions correct |
| Reset style | CONSISTENT — active-low async `negedge rst_n`, single `sys_clk` domain everywhere |
| localparam prefix `L_` | CONSISTENT — `L_DEPTH`, `L_D`, `L_DRAIN_W`, `L_REG_*`, `L_ADDR_W` |
| Enum `ALL_CAPS` | CONSISTENT — `S_IDLE`/`A_IDLE` families |
| FSM coding style | CONSISTENT — two-block (comb next-state + ff state) in both `tile_ctrl_fsm` and `apb_regfile` |
| Instance prefix `u_` | CONSISTENT — all instances; SRAM macros use `u_mem_` per storage rule |
| `unique case` usage | CONSISTENT — used in all FSMs and AGU mode decode |
| Lint-suppression hygiene | CONSISTENT — narrow `lint_off/on UNUSEDSIGNAL` pairs with rationale comments |

No naming or structural divergence across modules. Naming standardized to `rtl/` directory names.

## Findings

### MEDIUM CR-1: `apb_regfile` empty `if (i_psel) begin end` block
`apb_regfile.sv:150-151` contains a no-op `if (i_psel) begin end`. Dead code; reads as an unfinished edit. Remove for clarity. No functional impact (synthesizes away).

### MEDIUM CR-2: `agu` deep conditional nesting in counter cascade
`agu.sv:103-149` — the WS/OS carry cascade nests 5 levels deep (`at_last_N → M → K → B`). Functionally correct and proven by integration sweep, but hard to maintain. Recommend extracting a helper function or a carry-chain table. Maintainability only.

### MEDIUM CR-3: `agu` output gating relies on subtle pipeline alignment
`agu.sv:235-238` latches `s1_wgt_gate_q`/`s1_out_gate_q` against `l_M_q`/`l_N_q` of the same cycle that feeds `s1_*_base_q`. Correct, but the WS-weight-gate (`l_M==0 && l_N==0`) coupling to the S1 register stage is implicit. Add an assertion or comment cross-ref to `agu.md §9.3`. Maintainability.

### LOW CR-4: magic constant `2*N + 15` in drain counter
`tile_ctrl_fsm.sv:87` — `L_DRAIN_W'(2*N + 15)` encodes worst-case skew-chain + pipeline drain depth. Replace literal `15` with a named localparam (e.g., `L_PIPE_FLUSH = 15`) tied to AGU pipeline depth + mux latency. Cosmetic/maintainability.

### LOW CR-5: `bank_rd_mux_act` / `_wgt` are byte-identical
The two mux modules differ only in name/comment. Acceptable (keeps act/wgt I/O contracts independent for future divergence), but a single parameterized `bank_rd_mux` would reduce duplication. Documented design choice — see design-review.md DR-3. No action required.

### LOW CR-6: `sram_sp` read-during-write returns zero on write cycle
`sram_sp.sv:27-28` — on a write (`i_we`), `o_rdata <= '0`. This is a deliberate no-read-on-write policy. Correct for this design (compute and fill never target the same buffer half due to ping-pong invariant), but document that RDW is undefined/zeroed so a future shared-port use does not assume read-first. Maintainability.

## Anti-Pattern Scan

| Anti-pattern | Result |
|--------------|--------|
| Magic numbers | 1 instance (CR-4); otherwise localparam'd |
| Deep nesting | 1 instance (CR-2, AGU cascade) |
| Oversized modules | NONE — largest is `tiling_engine_top` (417 lines, pure structural) |
| Code duplication | bank_rd_mux pair (CR-5, intentional); skew FIFO act/wgt share structure (intentional mirror) |
| Latch inference | NONE — all `always_comb` fully assigned; `unique case` with default |
| Blocking/non-blocking mix | NONE — `=` in comb, `<=` in ff throughout |
| Incomplete sensitivity | NONE — `always_comb`/`always_ff` used exclusively |
| Dead code | 1 instance (CR-1) |

## Resolution of Prior-Phase Findings

| Origin | Finding | Status in RTL |
|--------|---------|---------------|
| P4 gate | `bank_rd_mux` must be combinational (2-cycle latency caused skid overflow, deadlock M≥4) | RESOLVED — `bank_rd_mux_*.sv:21-22` pure passthrough; header documents root cause |
| P4 gate | `o_push_ready` end-to-end wiring | RESOLVED — `tiling_engine_top.sv:295-296,396,410` connected; AGU gates on it `agu.sv:70-71` |
| P5 open | AGU `o_push_ready` gating (1-cycle slip risk) | RESOLVED — `agu.sv:70-71` `stall` is same-cycle combinational from `~i_fifo_*_push_ready`; valid masked `agu.sv:277-279` by `{N{!stall}}` same cycle. No slip. |
| P5 formal | skid/drain must not gate on `i_drain_req` | RESOLVED — `skew_fifo_act.sv:84-86,110` comments + code confirm not gated |

All prior findings resolved. No regressions introduced.

> Cross-ref: the same-cycle stall path analyzed here is examined for STA closure in design-review.md **DR-1** (combinational backpressure timing watch item).

## Verdict

**PASS.** Code is production-clean, convention-compliant, and lint-clean (P4 gate: `verilator --lint-only` 0 errors). All 6 findings are MEDIUM/LOW maintainability items with zero functional or synthesis risk. The P5 open item (AGU push-ready gating) is confirmed closed by same-cycle combinational freeze analysis.

## Consistency Check 1 Log
- Date: 2026-05-31
- Items checked: 5 (scoring scale, severity labels, terminology, finding overlap, module names)
- Inconsistencies found: 1
- Corrections applied:
  - Added cross-reference from this document's same-cycle stall analysis to design-review.md DR-1 (combinational backpressure timing). Both documents now agree: functionally closed (P5 open item), STA-confirmation deferred to P5B/synth.
  - Verified scoring scale identical (1–10, shared anchors) and severity taxonomy identical (HIGH/MEDIUM/LOW) across both Wave 1 docs.
  - Verified module names standardized to rtl/ directory names in both docs.
  - Confirmed finding cross-links: CR-5 ↔ DR-3 (bank_rd_mux duplication); CR-1/CR-2/CR-4/CR-6 cited in design-review §5 debt inventory.

## Consistency Check 2 Log
- Date: 2026-05-31
- Items checked: 6 (narrative coherence, traceability, completeness, terminology, no contradictions, diagram consistency)
- Inconsistencies found: 0
- Corrections applied: none — all 13 scored modules appear in design-note-modules.md; every finding (CR-1..6) is carried into improvements.md (F1..F7) with matching severity; terminology and the same-cycle backpressure framing agree across all 4 deliverables.
