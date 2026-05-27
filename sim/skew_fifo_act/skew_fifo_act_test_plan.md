# Test Plan — skew_fifo_act

Upstream: docs/phase-3-uarch/skew_fifo_act.md; REQ-F-005, REQ-F-008, REQ-A-011, REQ-U-004.

## ECP
- Row index: 0 (passthrough), 1, 7, 15 (max depth).
- Push/pop combos: push-only, pop-only, push+pop simultaneous, neither.
- Drain mode: drain_req=1 disables push.

## BVA
- Depth boundary: occupancy 0, mid, full=i.
- Data: {8'h00, 8'hFF, alternating}.

## STT (per-row shift chain)
- All cleared on rst_n.
- Occupancy walks 0→i during fill; stays at i in steady state; walks i→0 during drain.

## DT
| drain_req | push_valid[i] | pop_ready[i] | occupancy_action |
|---|---|---|---|
| 0 | 1 | 1 | shift (in+out) |
| 0 | 1 | 0 | shift-in, hold tail (fills toward i) |
| 0 | 0 | 1 | shift-out (drains by 1) |
| 1 | x | derived | push gated; pop until empty |

## AC mapping
- REQ-F-005.AC-1: depth = row_idx (verify via elaboration param).
- REQ-F-005.AC-4: overflow == 0 (assertion).
- REQ-F-005.AC-5: underflow == 0 (assertion).
- REQ-F-008: per-lane valid/ready handshake.
- REQ-U-004.AC-1: 16 shift chains depths 0..15 instantiated.

## Coverage
- Line ≥60%; cg: per-row {occupancy, push/pop combination, drain state}.
