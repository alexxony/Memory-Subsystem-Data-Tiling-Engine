# Requirement Implementability Delta — Phase 3

- Date: 2026-05-11
- Scope: Implementability scan of every P1 + P2 + P3 iron requirement

## Implementability Status

| REQ ID | Implementable in Phase 4 RTL? | Risk | Notes |
|--------|-------------------------------|------|-------|
| REQ-F-001 | YES | Low | buffer_toggle + paired SRAM macros |
| REQ-F-002 | YES | Low | structural lane↔bank assignment |
| REQ-F-003 | YES | Low | agu_mode_ctrl + APB MODE register |
| REQ-F-004 | YES | Low | 3-stage AGU pipeline (REQ-U-003 interp) |
| REQ-F-005 | YES | Low | shift-chain skew FIFOs |
| REQ-F-006 | YES | Low | 24-register apb_regfile |
| REQ-F-007 | YES | Low | 8-state tile_ctrl_fsm |
| REQ-F-008 | YES | Low | per-edge valid/ready handshake |
| REQ-F-009 | YES | Low | SP SRAM wrapper (REQ-U-001) |
| REQ-F-010 | YES | Low | sram_out_bank_group + buffer_toggle |
| REQ-F-011 | YES | Low | async-assert/sync-deassert reset tree |
| REQ-P-001 | YES | Med | Achievable when software meets tile_compute_cycles ≥ tile_fill_cycles (programming-model constraint per architecture.md §11) |
| REQ-P-002 | YES | Low | Structural |
| REQ-P-003 | YES | Low | FSM S_DONE→S_IDLE→S_CONFIGURE chain + ping-pong pre-fill |
| REQ-P-004 | YES | Med | 1 GHz @ 28nm SS achievable with AGU pipelining; full sign-off in Phase 5 |
| REQ-P-005 | YES | Low | Bounded by tile_size_bytes/fill_BW + 2N + max_skew |
| REQ-A-001..012 | YES | Low | Architecture-level requirements directly implemented |
| REQ-U-001..005 | YES | Low | Phase 3 self-determined; consistent with policy |

## High-Risk Items

None. All Med-risk items have explicit mitigations documented:
- REQ-P-001: programming-model constraint exposes the tile-sizing requirement to software
- REQ-P-004: AGU pipelining (REQ-U-003) addresses the critical-path concern; remaining blocks have ≤0.50 ns budget which is well within 28nm reach

## Implementability Delta vs P1/P2

- Phase 1 estimated 200 FFs for AGU; Phase 3 estimate is ~800 FFs (4x) due to added pipeline registers. This is gate-count growth, not implementability concern.
- Phase 1 estimated 8 FSM states for tile_ctrl_fsm; Phase 3 confirms 8 (3-bit binary).
- Phase 2 macro count: 16 act + 16 wgt + 16 out = 48; Phase 3 with paired-macro = 32 + 32 + 32 = 96 macros total. This is internal SRAM compiler concern, not architectural.

All deltas are within expected micro-architecture refinement range.

## Verdict

All 33 (16 P1 + 12 P2 + 5 P3) iron requirements are implementable in Phase 4. No requirement is at risk of dropping.
