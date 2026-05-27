# Phase 1 Research Review — Round 1

- Date: 2026-05-07
- Reviewer: rtl-architect (in-context, no domain chief — domain not in routing table)
- Round: 1 of 3 (mandatory)

## Scope of Review

- docs/phase-1-research/iron-requirements.json
- docs/phase-1-research/open-requirements.json
- docs/phase-1-research/io_definition.json
- docs/phase-1-research/timing_constraints.json
- docs/phase-1-research/solution-tree.json
- docs/phase-1-research/candidate-comparison.md
- docs/phase-1-research/selected-approach.md
- docs/phase-1-research/literature-survey.md
- docs/phase-1-research/domain-analysis.md
- docs/phase-1-research/feature-coverage.md

## Findings

### F1.1 [HIGH] Output bank ping-pong write/drain conflict not in iron-requirements
- Issue: domain-analysis.md Issue 5 identifies SRAM_O ping-pong but no REQ enforces it.
- Recommendation: Strengthen REQ-F-001 acceptance criteria or add new REQ-F-010 for output buffer ping-pong.

### F1.2 [HIGH] Skew FIFO drain semantics underspecified
- Issue: domain-analysis.md Issue 1 raises the question; resolution not encoded as REQ.
- Recommendation: Add explicit acceptance criteria to REQ-F-005 about tile-boundary drain.

### F1.3 [MED] AGU loop nest count is in OPEN but not constrained by iron
- Issue: REQ-F-004 says "generate addresses each cycle" but doesn't bound nest depth.
- Recommendation: Iron at minimum 3-loop nest (M, N, K); deeper is OPEN-1-005.

### F1.4 [MED] First-tile fill latency formula uses undefined sram_fill_bw
- Issue: REQ-P-005 references "sram_fill_bw" without definition.
- Recommendation: Bind to AXI throughput (64 bits/cycle default) or mark as Phase 2 to define.

### F1.5 [MED] Bank conflict assertion verification methodology not bound to iron
- Issue: REQ-F-002 says structurally zero, but the check is in Verification Hooks (sec 8 domain-analysis).
- Recommendation: Move "RTL assertion + simulation event monitor" into REQ-P-002 acceptance criteria explicitly (already there — verify).

### F1.6 [LOW] AXI4 DMA in io_definition.json conflicts with OPEN-1-006 (scope still open)
- Issue: io_definition lists DMA ports as default-include; OPEN says "user confirms".
- Recommendation: Mark io_definition DMA section as "conditional"; ensure default in OPEN-1-006 matches.

### F1.7 [LOW] BANK_DEPTH default 8192 in io_definition not consistent with OPEN-1-003 candidates
- Issue: 8192 entries × 8 bits = 8 KiB per bank; OPEN-1-003 default is 64 KiB.
- Recommendation: Update io_definition default to 8192*8b=8 KiB OR change to 65536 entries; align with OPEN-1-003 default.

### F1.8 [LOW] iron-requirements summary.iron_count = 14 but functional+performance = 9+5=14, OK
- Issue: Audit confirms count.
- Status: PASS, no action.

### F1.9 [HIGH] No requirement covers initialization / reset behavior
- Issue: REQ list omits power-on reset semantics.
- Recommendation: Add REQ-F-010 (or extend REQ-F-007) for reset state: AGU idle, FSM idle, no spurious DMA.

### F1.10 [MED] Skew FIFO depth scaling not verified for non-default N
- Issue: depth = i for row i works for N=16; need general formula in REQ-F-005.
- Recommendation: REQ-F-005 already says "depth = i for i in [0, N-1]" — clear, OK.

## Convergence Status

NOT CONVERGED — 2 HIGH (F1.1, F1.2, F1.9), 4 MED, 3 LOW findings.

Proceed to Round 2 with revisions to iron-requirements.json.
