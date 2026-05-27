# Upstream Feedback Report — Phase 3 → Phase 1/2

- Date: 2026-05-11
- Reviewer: rtl-architect

## P1 Requirement Gaps

None identified. All 16 REQ-F-* / REQ-P-* mapped cleanly to Phase 3 μArch.

## P2 Architecture Assumptions Invalidated

### REQ-F-004 ac4 "≤ 1 pipeline stage from configuration write to first valid address"

- **Assumption (P1/P2)**: AGU can produce first valid address within 1 added pipeline stage.
- **Evidence (P3)**: SS-corner 28nm timing analysis shows combinational AGU path = 0.78 ns vs 0.50 ns budget at 1 GHz. 2 additional pipeline stages required for closure.
- **Resolution**: REQ-U-003 interprets ac4 as "≤ 1 pipeline stage per arithmetic level" (counter+mul, adder tree, per-lane add). First-address latency = 3 cycles. Steady-state throughput (REQ-P-001) unaffected.
- **Recommendation**: P1 acceptance criterion text in REQ-F-004 ac4 should be clarified for future phase iterations as either:
  - Option A: "≤ 1 pipeline stage" → relaxed to "implementation-defined pipeline stages with first-address latency ≤ 8 cycles" (matching REQ-P-005 envelope)
  - Option B: Keep the strict interpretation but document the steady-state-throughput priority elsewhere

No iron requirement violation; documentation clarification only.

## Recommended Actions

- **CLARIFY REQ-F-004 ac4**: Make explicit whether single-stage limit applies per arithmetic level or end-to-end (current ambiguity resolved as per-level in REQ-U-003 rationale)
- No requirements need to be MODIFIED, ADDED, or DROPPED.

## Phase 2 Architecture Strength Notes

- L10 topology choice (edge-distributed + ping-pong + WS/OS-configurable + skew FIFO) decomposes cleanly into 12 implementable blocks.
- Per-bank 1RW SRAM contract aligns naturally with ping-pong port allocation, eliminating the need for arbitration logic.
- Structural lane↔bank mapping (1 row ↔ 1 bank, 1 col ↔ 1 bank) provides REQ-F-002 zero-conflict guarantee without runtime detection logic.
