# Ambiguity Assessment — Phase 1 Research

- Date: 2026-05-07
- Methodology: 3-axis weighted score (Goal 40%, Constraint 30%, AC 30%)
- Reference: p1-spec-research-policy Ambiguity Score Protocol

## Per-Axis Scoring

### Axis 1: Goal Ambiguity (weight 0.40)

**Score: 0.20 (mostly clear)**

- User clearly stated: "온칩 메모리(SRAM)에서 Systolic Array로 데이터를 효율적으로 공급하는 Tiling Engine"
- 3 core challenges explicitly enumerated (Double Buffering, Bank Conflict, Data Reuse with WS/OS).
- Mild ambiguity: SA dimension, datatype, scope of DMA inclusion — all captured as OPEN items.
- No fundamental confusion about the goal.

### Axis 2: Constraint Ambiguity (weight 0.30)

**Score: 0.50 (significant)**

- User did NOT specify: clock frequency, process node, area budget, power envelope, target SA dimension, datatype, DMA inclusion.
- Phase 1 made reasonable defaults (1.0 GHz, 28nm, INT8, 16x16) but all flagged for confirmation.
- Constraint section explicitly notes 14 assumed parameters (A-1..A-14) requiring user audit.
- Mitigated by capturing all in OPEN-requirements with default candidates.

### Axis 3: Acceptance Criteria Ambiguity (weight 0.30)

**Score: 0.15 (mostly testable)**

- All iron requirements have measurable AC (cycle counts, event counters, percentage thresholds).
- "PE utilization >= 95%" is testable.
- "Bank conflict count == 0" is testable.
- "Skew FIFO depth = i for row i" is testable.
- One mild fuzziness: "Architecture-Ready" qualitative term — but bounded by checklist.

## Weighted Score

```
ambiguity_score = 0.40 × 0.20 + 0.30 × 0.50 + 0.30 × 0.15
                = 0.080 + 0.150 + 0.045
                = 0.275
```

## Gate Decision

**0.275 ≤ 0.30 → PASS**

Phase 1 ambiguity gate **PASSED**.

## Caveat

Constraint ambiguity (0.50) is the dominant contributor. Phase 2 entry MUST
prioritize confirming the 14 assumed parameters with user, especially:

- A-1 (SA dimension)
- A-4/A-5 (frequency, process node)
- A-6 (throughput target)
- A-10 (DMA interface)
- A-13 (verification strategy)

If user provides explicit confirmations, constraint ambiguity drops to ~0.10
and overall score drops to ~0.13 (clearly PASS).

## Phase 2 Reviewer Focus

Per policy "Phase 2 reviewers prioritize clarifying those axes":
- Phase 2 architecture review SHALL revisit each A-1..A-14 assumption.
- Phase 2 SHALL convert resolved OPEN items into iron requirements (REQ-F-* / REQ-P-*).
- Phase 2 SHALL re-score ambiguity at end of phase.
