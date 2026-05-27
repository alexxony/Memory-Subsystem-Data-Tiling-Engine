# Phase 1 Research Review — Round 2

- Date: 2026-05-07
- Reviewer: rtl-architect
- Round: 2 of 3 (mandatory)

## Rebuttal Section (Round 1 findings)

| Finding | Severity | Action | Rationale |
|---------|----------|--------|-----------|
| F1.1 Output ping-pong missing | HIGH | ACCEPTED — added REQ-F-010 | Genuine gap; SA write vs DMA drain conflict otherwise possible |
| F1.2 Skew drain underspecified | HIGH | ACCEPTED — added drain criteria to REQ-F-005 | Otherwise stale data carries cross-tile boundary |
| F1.3 AGU loop nest not constrained | MED | ACCEPTED — added 3-loop minimum to REQ-F-004 | Provides hard floor while keeping deeper nest in OPEN-1-005 |
| F1.4 sram_fill_bw undefined | MED | ACCEPTED — bound to AXI data width default | Clarified as bytes-per-cycle expression |
| F1.5 Bank conflict assertion | MED | REJECTED (no change) | REQ-P-002 acceptance criteria already mention RTL assertion + simulation event monitor; verified |
| F1.6 io_definition DMA conflict | LOW | ACCEPTED — clarified as CONDITIONAL | Ensures alignment with OPEN-1-006 |
| F1.7 BANK_DEPTH inconsistency | LOW | ACCEPTED — updated default to 65536 | Matches OPEN-1-003 default 64 KiB |
| F1.8 iron count check | LOW | NO ACTION (passed audit) | Confirmed 14 → now 16 after F1.1+F1.9 additions |
| F1.9 Reset behavior missing | HIGH | ACCEPTED — added REQ-F-011 | Critical for power-on safety |
| F1.10 Skew depth scaling | MED | NO ACTION | REQ-F-005 already correctly states formula |

## Round 2 Re-review (post-revision)

### F2.1 [LOW] timing_constraints.json should reference new REQ-F-010 in block budget for output bank port
- Status: Cosmetic; Phase 2 will refresh budgets. Defer.

### F2.2 [LOW] feature-coverage.md should add REQ-F-010 and REQ-F-011 to coverage table
- Action: Update feature-coverage.md to include REQ-F-010 and REQ-F-011.

### F2.3 [LOW] open-requirements iron-ratio summary statement (in iron-requirements.json) should be auto-generated, not hardcoded
- Status: Cosmetic; Phase 2 toolchain may automate. No blocking action.

### F2.4 [INFO] Domain expert routing limitation noted
- Domain (AI accelerator memory subsystem) is not in routing table.
- Default rtl-architect coverage is sufficient because all reasoning is HW-arch level.
- Recommend: project owner consider creating an `accelerator-memory-expert` domain package for future iterations.

## Convergence Status

CONVERGED for HIGH and MED findings. Only LOW cosmetic items remain.

Per policy, Round 3 mandatory even after convergence — proceed.
