# Test Plan — apb_regfile

Upstream: docs/phase-3-uarch/apb_regfile.md; REQ-F-006, REQ-F-007, REQ-A-009, REQ-U-002.

## ECP (Equivalence Classes)
- Address class: valid in-map (24 regs), valid hole (read 0), out-of-map (>4KiB wraps via 12b paddr).
- Access type: READ, WRITE.
- Bus phase: SETUP, ACCESS, IDLE.
- CTRL.tile_start: 0-pulse, 1-pulse.
- Mid-tile vs idle-tile writes (shadow vs commit visibility).

## BVA (Boundary Values)
- paddr=12'h000 (CTRL), 12'h05C (IRQ_STATUS), 12'h060 (first invalid in low map).
- pwdata={32'h0, 32'hFFFF_FFFF, 32'h5555_5555, 32'hAAAA_AAAA}.
- Back-to-back transactions: zero idle, max idle.

## STT (State Transition — apb_fsm)
- A_IDLE→A_SETUP (psel & !penable).
- A_SETUP→A_ACCESS (psel & penable).
- A_ACCESS→A_IDLE (pready).
- Reset → A_IDLE within 1 cycle.

## DT (Decision Table — commit)
| busy | tile_start_pulse | shadow_write | commit | main updates |
|---|---|---|---|---|
| 0 | 1 | any | yes | shadow→main |
| 1 | 1 | any | (W1P latched, commits at S_CONFIGURE entry) | deferred |
| any | 0 | yes | no | main stays |

## Acceptance Criteria mapping
- REQ-U-002.AC-1: i_pclk=sys_clk, i_presetn=sys_rst_n verified in top.
- REQ-U-002.AC-3: 2-cycle APB transaction (assertion: o_pready in ACCESS).
- REQ-F-006.AC2: shadow→main on tile_start; mid-tile writes don't corrupt.

## Coverage targets
- FSM: 100% state, 100% arc.
- Line: ≥60%.
- Functional cg: APB phase × access type, addr coverage.
