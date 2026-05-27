# Test Plan — tile_ctrl_fsm

Upstream: docs/phase-3-uarch/tile_ctrl_fsm.md; REQ-F-007, REQ-F-011, REQ-A-012, REQ-P-003.

## ECP
- Trigger source: tile_start (normal), tile_abort (mid-tile).
- fill_complete: pre-asserted, delayed, never (timeout).
- skew_empty: drains in {0,1,15,N} cycles.

## BVA
- drain_counter init = 2N+15 = 47 (N=16).
- abort_timer max = 4 cycles.

## STT (FSM 8 states)
- S_IDLE→S_CONFIGURE (enable & tile_start).
- S_CONFIGURE→S_FILL_WAIT (1 cyc commit).
- S_FILL_WAIT→S_COMPUTE (fill_complete | already_filled).
- S_COMPUTE→S_DRAIN (agu_last_addr).
- S_DRAIN→S_DONE (drain_count==0 & skew_empty==2'b11).
- S_DONE→S_IDLE (1 cyc auto).
- Any (running) → S_ABORT (tile_abort).
- S_ABORT→S_IDLE (≤4 cycles).

## DT (output)
| state | tile_busy | tile_done | agu_tile_start | skew_drain_req | buffer_toggle_pulse |
|---|---|---|---|---|---|
| S_IDLE | 0 | 0 | 0 | 0 | 0 |
| S_CONFIGURE→S_FILL_WAIT | 1 | 0 | 1 | 0 | 0 |
| S_COMPUTE | 1 | 0 | 0 | 0 | 0 |
| S_DRAIN | 1 | 0 | 0 | 1 | 0 |
| S_DONE | 1 | 1 | 0 | 0 | 1 |

## AC mapping
- REQ-A-012: 8 states 3-bit encoded.
- REQ-F-011: reset → S_IDLE ≤4 cycles.
- REQ-P-003: S_DONE→S_IDLE 1 cycle.

## Coverage
- FSM: 100% state, ≥80% arcs.
- Line: ≥60%.
