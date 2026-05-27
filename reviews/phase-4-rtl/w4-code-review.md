# Wave 4 Code Review — Phase 4 RTL

- Phase: 4 (RTL Implementation)
- Date: 2026-05-12
- Reviewer: rtl-critic (structural verification + manual code review)
- Scope: 11 modules + `sram_sp` wrapper + `tiling_engine_top`

## Verdict Summary

| Module | Lint | uArch | Interface | FSM | Style | Verdict |
|--------|------|-------|-----------|-----|-------|---------|
| agu | PASS | PASS | PASS | PASS | PASS | REVIEW_PASS (after W5 fix) |
| apb_regfile | PASS | PASS | PASS | PASS | PASS (after W5 fix) | REVIEW_PASS |
| tile_ctrl_fsm | PASS | PASS | PASS | 8 states ✓ | PASS | REVIEW_PASS |
| buffer_toggle | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| sram_act_bank_group | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| sram_wgt_bank_group | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| sram_out_bank_group | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| bank_rd_mux_act | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| bank_rd_mux_wgt | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| skew_fifo_act | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| skew_fifo_wgt | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| sram_sp | PASS | PASS | PASS | n/a | PASS | REVIEW_PASS |
| tiling_engine_top | PASS | PASS | PASS | n/a | PASS (after W5 fix) | REVIEW_PASS |

All 13 RTL files: **REVIEW_PASS**.

## Structural Verification

### FSM Coverage
- `tile_ctrl_fsm`: 8 states {S_IDLE, S_CONFIGURE, S_FILL_WAIT, S_COMPUTE, S_DRAIN, S_DONE, S_ABORT, S_RESERVED} match μArch §4. PASS
- `apb_regfile`: 3 states {A_IDLE, A_SETUP, A_ACCESS} match μArch §6. PASS
- `agu`: 2-state local FSM via `agu_active_q` matches μArch §6.3. PASS

### Pipeline Depth
- `agu`: 3 stages (S0 counter+mul comb → S1 adder tree REG → S2 per-lane add + addr FF) matches μArch §5.1. PASS

### Port Compliance
- All ports use `i_`/`o_` prefix; clk/rst_n exempt per convention. PASS
- AGU ports match μArch §8 signal naming. PASS
- APB regfile ports match μArch §10 + standard APB. PASS
- Top exposes APB slave + SA edges + fill interface per `io_definition.json`. PASS

## W5 Bugfix Summary

| ID | Module | Severity | Finding | Fix |
|----|--------|----------|---------|-----|
| F1 | apb_regfile | MAJOR | `wire wr_en` violates "logic only" convention | Replaced with `logic wr_en; assign wr_en = ...` |
| F2 | agu | MAJOR | `s1_out_gate_q` hard-wired to 0 → `o_out_addr_valid` always 0, violating spec §9.3 drain semantics | Added `i_drain_active` input; gate now follows drain phase |
| F3 | tiling_engine_top | MAJOR | `fill_complete = i_fill_valid` (single-cycle) caused tile_ctrl_fsm to oscillate in S_FILL_WAIT | Added `fill_arrived_q` sticky latch; level for FSM, per-cycle ack for downstream |

## Re-Lint After W5

```
verilator --lint-only -Wall --top-module tiling_engine_top -f rtl/filelist_top.f
Result: 0 errors, 0 warnings (Verilator 5.047)
```

## Coding Conventions Audit

- Port prefix `i_`/`o_`/`io_`: VERIFIED on all 13 files
- Clock/reset naming `clk`/`rst_n` (single sys_clk domain per REQ-U-002): VERIFIED
- `logic` only (no `reg`/`wire`): VERIFIED after F1
- `always_ff`/`always_comb` (no bare `always`): VERIFIED
- Instance prefix `u_`, generate prefix `gen_`: VERIFIED
- Parameter `UPPER_SNAKE_CASE`, localparam `L_` prefix: VERIFIED

## REQ-U-* Trace Status

| REQ | Module(s) | Status |
|-----|-----------|--------|
| REQ-U-001 (SP SRAM wrapper) | sram_*_bank_group, sram_sp | MAPPED |
| REQ-U-002 (single sys_clk domain) | tiling_engine_top (single clk/rst_n) | MAPPED |
| REQ-U-003 (3-stage AGU pipeline) | agu (S0/S1/S2) | MAPPED |
| REQ-U-004 (shift-chain skew FIFO) | skew_fifo_act, skew_fifo_wgt | MAPPED |
| REQ-U-005 (paired SP macros per bank) | sram_*_bank_group (bufA + bufB) | MAPPED |
