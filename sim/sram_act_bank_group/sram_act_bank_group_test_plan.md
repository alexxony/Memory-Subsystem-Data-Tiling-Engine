# Test Plan — sram_act_bank_group

Upstream: docs/phase-3-uarch/sram_act_bank_group.md; REQ-F-001, REQ-F-002, REQ-F-009, REQ-A-003, REQ-A-004, REQ-U-001, REQ-U-005.

## ECP
- Compute side: read with buf_idx=0 hits bufA, buf_idx=1 hits bufB.
- Fill side: write opposite half.
- Bank index: {0, 7, 15}.

## BVA
- Address: {0, 32'h1, 16'hFFFF}.
- Write data: {8'h00, 8'hFF, 8'h5A}.

## STT
- N/A (combinational mux + 1-cycle SRAM).

## DT
| compute_buf_idx | fill_buf_idx | bank.bufA accessed by | bank.bufB accessed by |
|---|---|---|---|
| 0 | 1 | compute(R) | fill(W) |
| 1 | 0 | fill(W) | compute(R) |

## AC mapping
- REQ-U-001.AC-1: SP wrapper instantiated (no TP/DP).
- REQ-U-001.AC-3: 1-cycle read latency.
- REQ-U-005.AC-1: 32 SP macros (16 banks × 2 halves).
- REQ-U-005.AC-3: zero R/W conflict on any macro.
- REQ-F-002: 16 banks, lane k → bank k.

## Coverage
- Line: ≥60%.
- Functional cg: bank_idx × buf_half × {read/write}.
