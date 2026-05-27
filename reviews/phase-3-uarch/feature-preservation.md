# Phase 3 Review: Feature Preservation

- Date: 2026-05-11
- Reviewer: rtl-architect
- Upper Spec: docs/phase-2-architecture/architecture.md (12 blocks, REQ-A-* + REQ-F-* + REQ-P-*)
- Verdict: **PASS**

## Feature Coverage Checklist

| Feature | Architecture Block (P2) | μArch Doc (P3) | Status |
|---------|-------------------------|----------------|--------|
| APB memory-mapped configuration (24 regs, 96 B) | apb_regfile | docs/phase-3-uarch/apb_regfile.md | COVERED |
| Tile lifecycle FSM (8-state, including S_ABORT) | tile_ctrl_fsm | docs/phase-3-uarch/tile_ctrl_fsm.md | COVERED |
| 4-loop affine AGU with WS/OS runtime mode | agu | docs/phase-3-uarch/agu.md §5, §9 | COVERED |
| 16-wide address fan-out (act+wgt+out) | agu | agu.md §9.1, §9.2, §9.3 (drain) | COVERED |
| WS dataflow (loop order batch,K,M,N; weight reuse=tile_M) | agu | agu.md §9.3 WS | COVERED |
| OS dataflow (loop order batch,M,N,K; acc reuse=tile_K) | agu | agu.md §9.3 OS | COVERED |
| Mode switch only at tile boundary (no cross-tile corruption) | agu, apb_regfile | agu.md §5.2; apb_regfile.md §8 | COVERED |
| 16 row-banks activation SRAM × 2 ping-pong halves | sram_act_bank_group | docs/phase-3-uarch/sram_act_bank_group.md | COVERED |
| 16 col-banks weight SRAM × 2 ping-pong halves | sram_wgt_bank_group | docs/phase-3-uarch/sram_wgt_bank_group.md | COVERED |
| 16 col-banks output SRAM (INT32 width) × 2 ping-pong halves | sram_out_bank_group | docs/phase-3-uarch/sram_out_bank_group.md | COVERED |
| Per-row skew FIFOs (depth = row_idx, 0..15) | skew_fifo_act | docs/phase-3-uarch/skew_fifo_act.md §3 | COVERED |
| Per-col skew FIFOs (depth = col_idx, 0..15) | skew_fifo_wgt | docs/phase-3-uarch/skew_fifo_wgt.md | COVERED |
| Drain on tile boundary (no stale data) | skew_fifo_*, tile_ctrl_fsm | skew_fifo_act.md §4.2; tile_ctrl_fsm.md §4 | COVERED |
| 16-lane SRAM read pipeline register | bank_rd_mux_act, bank_rd_mux_wgt | docs/phase-3-uarch/bank_rd_mux.md | COVERED |
| Ping-pong buffer index generator (compute + fill) | buffer_toggle | docs/phase-3-uarch/buffer_toggle.md | COVERED |
| SRAM-fill interface (replaces AXI) | tiling_engine_top | docs/phase-3-uarch/tiling_engine_top.md §3 | COVERED |
| Valid/ready handshakes (act_edge, wgt_edge, out_edge) | skew_fifo_*, sram_out, top | skew_fifo_act.md §8; protocol-assignments.md §2.1 | COVERED |
| Single-port SRAM (1RW/cycle) | All sram_*_bank_group | sram_*.md §3 (REQ-U-001) | COVERED |
| Zero bank-conflict (1 row/col ↔ 1 bank) | sram_*, agu | sram_*.md §5; agu.md §9.4 | COVERED |
| 0-cycle tile transition | tile_ctrl_fsm, buffer_toggle, agu | tile_ctrl_fsm.md §4 S_DONE→S_IDLE | COVERED |
| Reset to defined idle (≤4 cycles) | all blocks | clock-domain-map.md §6 | COVERED |
| First-tile fill bounded | agu, sram_*, skew_fifo_* | pipeline-diagram.md "First-Tile Latency" | COVERED |
| 1 GHz target frequency | all blocks | per-block §pipeline/storage with ns budgets | COVERED |
| INT8 act/wgt, INT32 acc | all datapath | tiling_engine_top.md §5 | COVERED |
| 4 GEMM tile dimensions (M, N, K, batch) | agu | agu.md §2.1, §9 | COVERED |
| 16x16 systolic array geometry support | agu, skew_fifo_*, sram_* | agu.md §1, §9 | COVERED |

## Boundary Preservation

- ✓ All 12 block names in architecture.md §2 preserved in docs/phase-3-uarch
- ✓ No unauthorized block merges
- ✓ No unauthorized block splits (sub-blocks within agu/apb_regfile are documented but do not break block boundaries)
- ✓ All inter-block interfaces from architecture.md §8 preserved

## Findings

### [Low] Finding-1: AGU first-address latency = 3 cycles vs Phase 2 stated "1 cycle"

Phase 2 architecture.md §3.3 states "1-cycle latency to first addr". Phase 3
inserts 2 additional pipeline stages for SS-corner 1 GHz timing closure (see
REQ-U-003). Phase 2 §3.3 already permitted: "Phase 3 may pipeline mul stage if
SS corner shows violation".

**Disposition**: Accepted with REQ-U-003 documentation. REQ-F-004 ac4 interpreted
per design-intent.md as steady-state throughput priority — first-addr latency
contributes to first-tile fill (REQ-P-005), which has an envelope much larger
than 3 cycles.

### [Low] Finding-2: Sub-block decomposition adds depth not in P2

Phase 3 decomposes agu into 7 sub-blocks, apb_regfile into 7 sub-blocks, etc. P2
treated these as single blocks. Per policy, sub-block decomposition is a Phase
3 deliverable and does not violate boundary preservation as long as external
interfaces are preserved.

**Disposition**: Accepted (consistent with policy "Module decomposition with rationale").

## Verdict

**PASS**: 100% feature coverage; both findings are Low-severity dispositions with rationale documented.
