# Phase 3 μArch — Summary

- Phase: 3 (Microarchitecture)
- Date: 2026-05-11
- Scope: Memory Subsystem Data Tiling Engine

## Deliverables Index

### Per-Block μArch Specifications

| Block | Doc |
|-------|-----|
| apb_regfile | docs/phase-3-uarch/apb_regfile.md |
| tile_ctrl_fsm | docs/phase-3-uarch/tile_ctrl_fsm.md |
| agu (focus) | docs/phase-3-uarch/agu.md |
| sram_act_bank_group | docs/phase-3-uarch/sram_act_bank_group.md |
| sram_wgt_bank_group | docs/phase-3-uarch/sram_wgt_bank_group.md |
| sram_out_bank_group | docs/phase-3-uarch/sram_out_bank_group.md |
| skew_fifo_act | docs/phase-3-uarch/skew_fifo_act.md |
| skew_fifo_wgt | docs/phase-3-uarch/skew_fifo_wgt.md |
| bank_rd_mux_(act,wgt) | docs/phase-3-uarch/bank_rd_mux.md |
| buffer_toggle | docs/phase-3-uarch/buffer_toggle.md |
| tiling_engine_top | docs/phase-3-uarch/tiling_engine_top.md |

### Cross-Cutting Artifacts

- Clock domain map: docs/phase-3-uarch/clock-domain-map.md (single sys_clk domain per REQ-U-002)
- Protocol assignments: docs/phase-3-uarch/protocol-assignments.md
- REQ→μArch traceability (100% coverage): docs/phase-3-uarch/req-uarch-traceability.md
- Iron requirements (REQ-U-001..005): docs/phase-3-uarch/iron-requirements.json
- Wonder log: docs/phase-3-uarch/wonder-log.md
- Upstream feedback: docs/phase-3-uarch/upstream-feedback-report.md
- Requirement delta: docs/phase-3-uarch/requirement-delta.md

### Reviews

- Feature preservation: reviews/phase-3-uarch/feature-preservation.md
- Round 1: reviews/phase-3-uarch/uarch-review-r1.md (8 findings, all resolved)
- Round 2: reviews/phase-3-uarch/uarch-review-r2.md (convergence achieved)
- Consolidated: reviews/phase-3-uarch/uarch-review.md
- Pipeline diagram: reviews/phase-3-uarch/pipeline-diagram.md

### BFM

- bfm/include/tiling_engine_bfm.h
- bfm/src/tiling_engine_bfm.c (LT-style pure C model, log emission)
- bfm/src/bfm_test_main.c (G4b test driver)
- bfm/Makefile
- bfm/logs/*.log (12 per-block I/O logs)

### ADRs

- docs/decisions/ADR-002.md ... ADR-006.md (5 key μArch decisions)

## Phase 3 OPEN Resolution

All 5 OPEN-2-* items resolved:

| OPEN | Decision | REQ-U |
|------|----------|-------|
| OPEN-2-001 | SP (single-port 1RW) SRAM wrapper | REQ-U-001 |
| OPEN-2-002 | Single sys_clk domain (i_pclk = sys_clk) | REQ-U-002 |
| OPEN-2-003 | 3-stage AGU pipeline (S0/S1/S2) | REQ-U-003 |
| OPEN-2-004 | Shift-chain skew FIFO | REQ-U-004 |
| OPEN-2-005 | Paired SRAM macros (32 per group) | REQ-U-005 |

Zero remaining opens (P4 entry invariant satisfied — no docs/phase-3-uarch/open-requirements.json produced).

## BFM Gate Results

- **G4a compilation**: PASS (`make build`, gcc -std=c11 -Wall -Wextra, no errors/warnings)
- **G4b functional correctness**: PASS (0 mismatches vs refc across 64 compute cycles × 16 lanes × 2 paths; skew_overflow=0, skew_underflow=0, bank_conflicts=0)
- **G4c per-block I/O log**: PASS (12 log files at bfm/logs/, matching the 12 blocks in architecture.md §2)

## Compliance Check

Phase 3 artifacts vs P1+P2 iron:
- P1 (REQ-F-* / REQ-P-*): 16/16 mapped
- P2 (REQ-A-*): 12/12 mapped
- Phase 3 new iron (REQ-U-*): 5
- Total iron in pipeline: 33

No upstream iron violations.

## Phase 4 Handoff

Phase 4 RTL implementation team receives:
- 11 per-block μArch specs (each with signal naming, pipeline stages, FSM, storage decision)
- Clock domain map (single sys_clk; no CDC)
- Protocol assignments (per interface)
- BFM per-block I/O logs (golden references for unit tests)
- iron-requirements.json (REQ-U-001..005 implementability contract)

Phase 4 entry conditions: all satisfied.

## Verdict

**PHASE 3 GATE: PASS**
