# μArch Spec — `tile_ctrl_fsm`

- Upstream: architecture.md §3.2
- Iron: REQ-F-007, REQ-F-011, REQ-A-012, REQ-P-003

## 1. Purpose

Tile lifecycle controller. Coordinates AGU, buffer_toggle, skew_fifo drain. 8 states per REQ-A-012.

## 2. Sub-block Decomposition

```d2
direction: down

tile_ctrl_fsm: "tile_ctrl_fsm (top)" {
  main_fsm: "main_fsm (8-state)" {shape: rectangle}
  abort_handler: "abort_handler (quiesce + 4-cyc timeout)" {shape: rectangle}
  drain_counter: "drain_counter (2N + max_skew countdown)" {shape: rectangle}
  irq_gen: "irq_gen (pulse on done/error)" {shape: rectangle}
}
```

## 3. Clock Domain

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| All `tile_ctrl_fsm.*` | sys_clk | sys_rst_n |

## 4. FSM Specification

States (3-bit encoding, one-hot considered but binary chosen for area):

| Encoding | State | Meaning |
|----------|-------|---------|
| 3'd0 | S_IDLE | reset / between tiles |
| 3'd1 | S_CONFIGURE | latch shadow → main; load AGU strides |
| 3'd2 | S_FILL_WAIT | wait for fill_complete (may bypass) |
| 3'd3 | S_COMPUTE | AGU streaming |
| 3'd4 | S_DRAIN | drain skew + SA pipe |
| 3'd5 | S_DONE | pulse tile_done, toggle buffer |
| 3'd6 | S_ABORT | abort quiesce |
| 3'd7 | RESERVED | unused (per REQ-A-012 "+ reserved") |

```mermaid
stateDiagram-v2
  [*] --> S_IDLE
  S_IDLE --> S_CONFIGURE: i_enable & i_tile_start
  S_CONFIGURE --> S_FILL_WAIT: 1 cycle (commit)
  S_FILL_WAIT --> S_COMPUTE: i_fill_complete | already_filled
  S_COMPUTE --> S_DRAIN: i_agu_last_addr & last_PE_in_flight
  S_DRAIN --> S_DONE: drain_count==0 & skew_empty
  S_DONE --> S_IDLE: 1 cycle (auto)
  S_IDLE --> S_ABORT: i_tile_abort & (running)
  S_FILL_WAIT --> S_ABORT: i_tile_abort
  S_COMPUTE --> S_ABORT: i_tile_abort
  S_DRAIN --> S_ABORT: i_tile_abort
  S_ABORT --> S_IDLE: abort_done (4 cycles max)
```

## 5. Outputs

| Output | Type | Asserted when |
|--------|------|---------------|
| `o_tile_busy` | level | state != S_IDLE |
| `o_tile_done` | pulse | S_DONE (1 cycle) |
| `o_agu_tile_start` | pulse | S_CONFIGURE → S_FILL_WAIT |
| `o_agu_mode` | level | always (latched from MODE.dataflow_mode in S_CONFIGURE) |
| `o_skew_drain_req` | level | S_DRAIN |
| `o_buffer_toggle_pulse` | pulse | S_DONE → S_IDLE edge |
| `o_irq` | pulse | S_DONE if irq_en |

## 6. Drain Counter

`drain_counter` initialized at S_COMPUTE→S_DRAIN transition to `2*N + 15`
(2N for SA latency + max skew depth 15). Decrements every cycle. When 0 and
`skew_empty[1:0]==2'b11` → transition to S_DONE.

## 7. Storage Inventory

| Storage | Bits | Type |
|---------|------|------|
| state_q | 3 | FF |
| drain_counter | 6 | FF |
| abort_timer | 3 | FF |
| mode_latched | 2 | FF |
| **Total** | ~14 | FF |

Reset: state_q → S_IDLE within 1 cycle (REQ-F-011 ac1 within 4 cycles ✓).

## 8. Signal Naming

`clk, rst_n, i_enable, i_tile_start, i_tile_abort, i_mode_select, i_fill_complete,
i_agu_last_addr, i_skew_empty[1:0], i_sa_ready_any,
o_tile_busy, o_tile_done, o_irq, o_agu_tile_start, o_agu_mode, o_skew_drain_req, o_buffer_toggle_pulse`.

## 9. REQ Traceability

| REQ | Section |
|-----|---------|
| REQ-F-007 | §4, §5 |
| REQ-F-011 | §7 reset |
| REQ-A-012 | §4 (8 states, 3-bit encoding) |
| REQ-P-003 | §5 S_DONE→S_IDLE 1-cycle, AGU start in next cycle |
