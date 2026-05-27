# Phase 3 μArch Review — Round 2

- Date: 2026-05-11
- Coordinator: rtl-architect
- Reviewers: rtl-architect, timing-advisor, ref-model-dev, bfm-dev

## Round 2 Findings (consolidated)

### [Med] Finding R2-1 (timing-advisor)

Confirm post-pipeline AGU per-stage budgets at SS corner.
- S0: 0.40 ns (counter + 32b mul) — within 0.50 ns budget
- S1: 0.45 ns (5-input adder tree REG) — within 0.50 ns budget
- S2: 0.30 ns (per-lane add + addr FF) — within 0.50 ns budget

PASS at SS corner with margin.

**Reviewer**: timing-advisor

### [Med] Finding R2-2 (ref-model-dev)

BFM functional correctness compared against refc:
- mismatches = 0 across 64 compute cycles, 16 lanes (act + wgt) = 2048 bitexact comparisons
- skew_overflow = 0, skew_underflow = 0, bank_conflicts = 0
- G4b gate PASS.

**Reviewer**: ref-model-dev

### [Med] Finding R2-3 (bfm-dev)

Per-block I/O log structure verification:
- 12 log files produced at bfm/logs/
- Format: cycle,dir,signal,addr_or_idx,data
- Phase 4 unit tests can consume directly as golden references
- G4c gate PASS.

**Reviewer**: bfm-dev

### [Low] Finding R2-4 (rtl-architect)

REQ-U-* trace links (`traces_to`) should be explicit for cross-phase decomposition completeness:
- REQ-U-001 → REQ-F-009, REQ-A-003 ✓
- REQ-U-002 → REQ-F-006, REQ-F-011, REQ-A-009 ✓
- REQ-U-003 → REQ-F-004, REQ-P-004, REQ-P-005 ✓
- REQ-U-004 → REQ-A-011, REQ-F-005 ✓
- REQ-U-005 → REQ-A-003, REQ-A-004, REQ-F-001 ✓

**Reviewer**: rtl-architect — VERIFIED.

### [Low] Finding R2-5 (timing-advisor)

Mode-switch hazard: confirm no race condition between APB shadow→main commit
and AGU first emission.

**Reviewer**: timing-advisor — RESOLVED (apb_regfile.md §8 commit is on `tile_start` pulse, which precedes S_CONFIGURE → AGU emission by 1+ cycles).

## Rebuttal (uarch-designer)

| Finding | Disposition | Rationale |
|---------|-------------|-----------|
| R2-1 | INFORMATIONAL | Per-stage budget confirmation. No action. |
| R2-2 | INFORMATIONAL | G4b PASS confirmation. No action. |
| R2-3 | INFORMATIONAL | G4c PASS confirmation. No action. |
| R2-4 | INFORMATIONAL | Traceability links verified. No action. |
| R2-5 | INFORMATIONAL | Hazard analysis verified. No action. |

No new findings requiring revision. All Round 2 findings are confirmations of Round 1 resolutions.

## Round 2 Convergence Check

- Round 1 → Round 2 finding delta: 8 → 5 findings, all Med/Low informational, no new Critical/High
- Critical resolved: 1/1 (R1-1)
- High resolved: 2/2 (R1-2, R1-3)
- Wonder log: no new High-risk assumptions in Round 2
- **Convergence achieved**: finding_delta < 0.1 of original count, all critical resolved, wonder stable

## Round 2 Verdict

**PASS** — converged after Round 2 (min_rounds=2 met).
