# Test Plan — agu

Upstream: docs/phase-3-uarch/agu.md; REQ-F-003, REQ-F-004, REQ-A-005, REQ-P-001, REQ-P-003, REQ-U-003.

## ECP
- Mode: WS (mode_select=2'b00), OS (2'b01), reserved (2'b10/11) — should hold idle.
- Tile shape: small (M=N=K=1), nominal (M=N=16, K=64), boundary (M=N=16, K=1).
- Backpressure: none, intermittent, sustained.
- Reset mid-emission.

## BVA
- bounds M/N/K/batch: {1, 2, 4095} (12-bit max).
- strides: {0, 1, max=2^32-1}.
- last_addr_pulse detection.

## STT (AGU 2-state)
- AGU_IDLE→AGU_EMIT (i_tile_start).
- AGU_EMIT→AGU_IDLE (last_addr & !backpressure).
- AGU_EMIT→AGU_EMIT (continued emission).

## DT (lane emission)
| state | backpressure | act_valid[k] | wgt_valid[k] | counters |
|---|---|---|---|---|
| IDLE | x | 0 | 0 | hold |
| EMIT | 0 | 1 | 1 (or gated WS) | increment |
| EMIT | 1 | 0 | 0 | freeze |

## AC mapping
- REQ-U-003.AC-1: 16 valid addresses/cycle steady state (≥99%).
- REQ-U-003.AC-3: first-addr latency = 3 cycles.
- REQ-F-004.AC1: N=16 lanes per buffer.
- REQ-F-003.AC2: WS reuse ≥ tile_M.
- REQ-F-003.AC3: OS reuse ≥ tile_K.
- REQ-F-002: zero bank conflict (lane k → bank k structural).

## Coverage
- FSM: 100%.
- Line: ≥60%.
- Functional: mode × tile_shape × backpressure.
