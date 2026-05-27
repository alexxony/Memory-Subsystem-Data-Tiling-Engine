# Test Plan — buffer_toggle

Upstream: docs/phase-3-uarch/buffer_toggle.md; REQ-F-001, REQ-F-010, REQ-F-011.

## ECP
- Toggle inputs: {compute_toggle, fill_done} crosses: {00, 01, 10, 11}.
- Reset: assertion present, deassertion check default (0, 1).

## BVA
- Back-to-back toggles, simultaneous toggle.

## STT
- compute_buf_idx_q toggles ONLY on compute_toggle pulse.
- fill_buf_idx_q toggles ONLY on fill_done pulse.

## DT
| compute_toggle | fill_done | next compute | next fill |
|---|---|---|---|
| 0 | 0 | hold | hold |
| 1 | 0 | flip | hold |
| 0 | 1 | hold | flip |
| 1 | 1 | flip | flip |

## AC
- REQ-F-011: reset (compute=0, fill=1) → disjoint compute and fill halves.

## Coverage
- Line: ≥60%.
- Functional cg: all 4 input combos × current state.
