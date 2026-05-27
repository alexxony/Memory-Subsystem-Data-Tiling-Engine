# REQ → μArch Traceability — Phase 3

- Phase: 3 (Microarchitecture)
- Date: 2026-05-11
- Coverage: **100%** (all P1+P2 iron requirements mapped to ≥1 μArch module/section)

## 1. P1 (REQ-F-* / REQ-P-*) Coverage

| REQ ID | μArch Module(s) | Section(s) | Status |
|--------|----------------|------------|--------|
| REQ-F-001 (double-buffering) | `buffer_toggle`, `sram_act_bank_group`, `sram_wgt_bank_group`, `sram_out_bank_group`, `tile_ctrl_fsm` | buffer_toggle.md §3; sram_*.md §3; tile_ctrl_fsm.md §4 | MAPPED |
| REQ-F-002 (zero bank conflicts) | `sram_act_bank_group`, `sram_wgt_bank_group`, `sram_out_bank_group`, `agu` | sram_*.md §5; agu.md §9.4 | MAPPED |
| REQ-F-003 (WS/OS runtime) | `agu`, `apb_regfile` | agu.md §5.2, §9.3; apb_regfile.md §5 MODE | MAPPED |
| REQ-F-004 (N addr/cycle) | `agu` | agu.md §9 | MAPPED |
| REQ-F-005 (diagonal skew) | `skew_fifo_act`, `skew_fifo_wgt`, `tile_ctrl_fsm` | skew_fifo_*.md §3, §4, §5; tile_ctrl_fsm.md §4 (drain) | MAPPED |
| REQ-F-006 (APB config) | `apb_regfile` | apb_regfile.md §5, §8 | MAPPED |
| REQ-F-007 (tile lifecycle) | `tile_ctrl_fsm`, `apb_regfile` | tile_ctrl_fsm.md §4; apb_regfile.md §5 CTRL | MAPPED |
| REQ-F-008 (valid/ready handshake) | `skew_fifo_act/wgt`, `sram_out_bank_group`, `bank_rd_mux_*`, `tiling_engine_top` | skew_fifo_*.md §8; sram_out.md §6; protocol-assignments.md §2.1 | MAPPED |
| REQ-F-009 (single-port SRAM) | `sram_act_bank_group`, `sram_wgt_bank_group`, `sram_out_bank_group` | sram_*.md §4 (SP wrapper) | MAPPED |
| REQ-F-010 (output ping-pong) | `sram_out_bank_group`, `buffer_toggle` | sram_out.md §2; buffer_toggle.md §3 | MAPPED |
| REQ-F-011 (reset to idle) | `tile_ctrl_fsm`, `agu`, `apb_regfile`, `buffer_toggle`, `bank_rd_mux_*`, `skew_fifo_*` | clock-domain-map.md §6; all per-block §reset rows | MAPPED |
| REQ-P-001 (≥95% PE util) | `agu`, `skew_fifo_*`, `tile_ctrl_fsm` | agu.md §7 (zero-bubble); skew_fifo §6 backpressure | MAPPED |
| REQ-P-002 (0 bank conflicts) | `agu` (structural lane↔bank) | agu.md §9.4 | MAPPED |
| REQ-P-003 (0-cycle tile transition) | `tile_ctrl_fsm`, `buffer_toggle`, `agu` | tile_ctrl_fsm.md §4 S_DONE→S_IDLE; agu.md §5.2 | MAPPED |
| REQ-P-004 (1 GHz) | All blocks (per-block ns budgets) | agu.md §5.1 (pipeline added); all other blocks within 0.5 ns | MAPPED |
| REQ-P-005 (bounded first-tile latency) | `agu`, `sram_*` | agu.md §5.1 (3 cyc); sram §4 (1 cyc) | MAPPED |

**P1 Coverage: 16/16 = 100%**

## 2. P2 (REQ-A-*) Coverage

| REQ ID | μArch Module(s) | Section(s) | Status |
|--------|----------------|------------|--------|
| REQ-A-001 (L10 topology) | All 11 in-scope blocks | tiling_engine_top.md §2 hierarchy | MAPPED |
| REQ-A-002 (N=16) | All parameterized blocks | tiling_engine_top.md §5 | MAPPED |
| REQ-A-003 (64 KiB act/wgt; 256 KiB×32b out per macro) | `sram_*_bank_group` | sram_act.md §4; sram_out.md §3 | MAPPED |
| REQ-A-004 (2-buffer ping-pong) | `buffer_toggle`, `sram_*` | buffer_toggle.md §3; sram_*.md §3 paired macros | MAPPED |
| REQ-A-005 (4-loop AGU) | `agu` | agu.md §2.1, §9 | MAPPED |
| REQ-A-006 (DMA out of scope) | `tiling_engine_top` | tiling_engine_top.md §3 (sram_fill_interface) | MAPPED |
| REQ-A-007 (GEMM only) | `agu` | agu.md §1 (GEMM tile dim only) | MAPPED |
| REQ-A-008 (INT8/INT32) | All datapath blocks | tiling_engine_top.md §5 (DATA_W=8, ACC_W=32) | MAPPED |
| REQ-A-009 (APB 32b/12b) | `apb_regfile` | apb_regfile.md §5, §6 | MAPPED |
| REQ-A-010 (TSMC 28nm, 1GHz) | All blocks (timing budgets) | agu.md §5.1 SS-corner closure | MAPPED |
| REQ-A-011 (skew register-array) | `skew_fifo_act/wgt` | skew_fifo_*.md §3, §9 | MAPPED |
| REQ-A-012 (8-state FSM) | `tile_ctrl_fsm` | tile_ctrl_fsm.md §4 | MAPPED |

**P2 Coverage: 12/12 = 100%**

## 3. Phase 3 OPEN-2-* Resolutions (forward-traceability)

| OPEN ID | Resolved by | μArch decision |
|---------|-------------|-----------------|
| OPEN-2-001 | REQ-U-001 | SP (single-port) SRAM wrapper (sram_act.md §3) |
| OPEN-2-002 | REQ-U-002 | Single sys_clk domain (apb_regfile.md §3) |
| OPEN-2-003 | REQ-U-003 | 1+1 stage AGU pipeline for SS closure (agu.md §5.1) |
| OPEN-2-004 | REQ-U-004 | Shift register chain skew FIFO (skew_fifo_act.md §2) |
| OPEN-2-005 | REQ-U-005 | Paired SP macros for ping-pong (sram_act.md §3) |

## 4. REQ-U-* (new in Phase 3) → μArch Coverage

| REQ-U-* | μArch Module(s) | Section(s) | Status |
|---------|-----------------|------------|--------|
| REQ-U-001 | sram_act/wgt/out_bank_group | sram_*.md §3 | MAPPED |
| REQ-U-002 | apb_regfile, tiling_engine_top, clock-domain-map | apb_regfile.md §3; clock-domain-map.md §1-§2 | MAPPED |
| REQ-U-003 | agu (S0/S1/S2 pipeline) | agu.md §5.1 | MAPPED |
| REQ-U-004 | skew_fifo_act/wgt | skew_fifo_act.md §2 | MAPPED |
| REQ-U-005 | sram_act/wgt/out_bank_group | sram_*.md §3 | MAPPED |

## 5. Coverage Summary

- P1 iron REQs mapped: 16/16 (100%)
- P2 iron REQs mapped: 12/12 (100%)
- P3 new REQ-U-* defined: 5
- P3 OPEN-2-* resolved: 5/5 (100%)
- **UNMAPPED REQs: 0** (P3 exit gate item)
