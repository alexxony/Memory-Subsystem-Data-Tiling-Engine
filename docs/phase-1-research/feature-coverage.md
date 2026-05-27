# Feature Coverage Audit — Phase 1 Research

- Date: 2026-05-07
- Source spec: User inline statement (not a formal spec document)

## 1. User-Stated Features

| User-Stated Feature | Iron REQ ID | Open REQ ID | Coverage Status |
|---------------------|-------------|-------------|-----------------|
| Tiling Engine (top-level goal) | REQ-F-001..009 | OPEN-1-001..010 | COVERED |
| Double Buffering | REQ-F-001 | OPEN-1-004 | COVERED |
| Compute / transfer overlap (utilization max) | REQ-F-001, REQ-P-001, REQ-P-003 | — | COVERED |
| Bank Conflict avoidance | REQ-F-002, REQ-P-002 | — | COVERED |
| Multiple PE concurrent access support | REQ-F-005, REQ-F-008, REQ-F-009 | — | COVERED |
| Data Reuse | REQ-F-003 | — | COVERED |
| Weight-Stationary support | REQ-F-003 | — | COVERED |
| Output-Stationary support | REQ-F-003 | — | COVERED |
| Address Generation Unit | REQ-F-004, REQ-F-006 | OPEN-1-005 | COVERED |

## 2. Implicitly Required Features (derived, not user-stated)

| Implicit Feature | Iron REQ ID | Open REQ ID | Justification |
|------------------|-------------|-------------|---------------|
| Skew injection (systolic geometry) | REQ-F-005 | — | Required by SA wavefront math |
| Configuration interface | REQ-F-006 | OPEN-1-009 | Software needs to program tile descriptors |
| Tile lifecycle control | REQ-F-007 | — | Operational necessity |
| SA edge handshake | REQ-F-008 | — | Producer/consumer protocol |
| SRAM port contract | REQ-F-009 | OPEN-1-003 | Implementation contract |
| Output buffer ping-pong (SA write vs DMA drain) | REQ-F-010 | OPEN-1-006 | Prevents output port contention |
| Reset / initialization behavior | REQ-F-011 | — | Power-on safety |
| Clock frequency target | REQ-P-004 | OPEN-1-010 | Realistic timing closure |

## 3. Out-of-Scope Items (intentionally excluded)

| Feature | Rationale |
|---------|-----------|
| Systolic Array PE design | User scoped to memory subsystem only |
| Off-chip memory PHY | Phase boundary (DDR/HBM controller is separate IP) |
| Top-level NoC | System-level concern |
| Bias / activation / pooling epilog ops | Compute side, not memory feed |
| Weight compression (sparsity) | Not requested |
| Dynamic tile size adaptation | Phase 2+ optimization |

## 4. Coverage Summary

- **Stated features**: 9/9 covered (100%)
- **Iron requirements**: 16 (11 functional + 5 performance) — added REQ-F-010 (output ping-pong) and REQ-F-011 (reset) in R1→R2 review
- **Open requirements**: 10
- **Iron ratio**: 16/(16+10) = 62% (above 30% target — healthy)

## 5. Reference Model Coverage Gap (N/A at Phase 1)

No reference model exists yet at Phase 1. Phase 2 will build C model;
coverage gaps identified at that point.

## 6. User Approval Items

The following assumptions are flagged for user confirmation in Phase 2 entry review:
- A-1 to A-14 from `design-intent.md`
- Default candidate selection L10 (OPEN-1-001)
- All 10 open items
