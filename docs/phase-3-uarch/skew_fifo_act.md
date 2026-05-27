# μArch Spec — `skew_fifo_act`

- Upstream: architecture.md §3.7
- Iron: REQ-F-005, REQ-F-008, REQ-A-011

## 1. Purpose

Per-row activation skew FIFO. 16 independent FIFOs of depth 0..15, providing
the diagonal injection geometry required by 16×16 systolic array west edge.

## 2. OPEN-2-004 Resolution — Shift Register Chain

**Decision**: Shift register chain (per-row FIFO of depth = row index).

Rationale (REQ-U-004):
- Per REQ-A-011, register-array FIFO required (not SRAM-based).
- Two reg-array variants: shift chain vs head/tail pointer FIFO.
- For **fixed depth at synth time** (skew depth is structurally fixed by N=16),
  shift chain is simpler:
  - Per row i: i-stage shift register (i flip-flops)
  - Push: clock_enable shifts data in; pop: tail is output (always-readable)
  - No pointer logic, no full/empty derivation arithmetic
- Head/tail pointer is valuable only if depth needs runtime adjustment (future N
  parameterization). For fixed N=16, the gate-count and verification effort
  savings of the shift chain outweigh the flexibility loss.

Logged as REQ-U-004.

## 3. Sub-block Decomposition

```d2
direction: down

skew_fifo_act: "skew_fifo_act (top)" {
  row_fifo_array: "skew_row_fifo[0..15] (depth = row_idx shift reg)" {shape: rectangle}
  drain_ctrl: "drain_controller (FSM-driven pop gate)" {shape: rectangle}
  status_aggr: "fifo_status_aggregator (empty/full/occupancy)" {shape: rectangle}
}
```

Per row `i ∈ [1..15]`: an `i`-stage shift register of width 8 b.
Row 0: pass-through (no FIFO).

| Row | Depth | Storage (bits) |
|-----|-------|----------------|
| 0 | 0 (passthrough) | 0 |
| 1 | 1 | 8 |
| 2 | 2 | 16 |
| ... | ... | ... |
| 15 | 15 | 120 |
| **Total** | | **960 bits** |

## 4. Operation (REQ-F-005)

### 4.1 Compute phase (S_COMPUTE)

Each cycle:
- Push: row i receives data from `bank_rd_mux_act` lane i (input to head)
- Pop: row i outputs data from tail of i-stage chain (latency exactly i cycles)
- Net effect: row i sees data delayed by i cycles → wavefront geometry satisfied

For row 0 (depth 0): direct passthrough, latency 0.

### 4.2 Drain phase (S_DRAIN)

`tile_ctrl_fsm.o_skew_drain_req = 1` → push side gated off, pop side continues
until all 15 rows' shift chains are empty. `skew_empty[0] = AND of all 16 rows empty`.

For row i with depth i: requires `i` additional pop cycles after push stops →
worst-case drain duration: 15 cycles.

### 4.3 Reset

`sys_rst_n` → all FFs cleared. Empty state by definition.

## 5. Overflow / Underflow (REQ-F-005 ac4/ac5)

- **Overflow**: impossible by construction. Push and pop occur on same clock
  edge; depth never exceeds chain length. Assertion: `occupancy[i] <= i` always.
- **Underflow**: occurs only if pop happens with empty chain. In steady-state
  compute, push and pop are simultaneous so occupancy stabilizes at depth `i`.
  Drain phase: pop continues but push stopped → occupancy walks down to 0 then
  stops (drain_ctrl gates pop when chain empty). Assertion: `pop_when_empty=0`.

Verification: SVA assertions to be added in Phase 4 RTL.

## 6. Backpressure

When SA asserts `i_act_ready[k]=0`, pop is gated for that row. If push
continues, occupancy grows toward depth limit (impossible to exceed). After 1
cycle of push-without-pop, the row may stall the AGU via `skew_full[k]` →
propagates to `agu.i_skew_act_full[k]`. AGU counter freeze in next cycle.

## 7. Clock Domain

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| All `skew_fifo_act.*` | sys_clk | sys_rst_n |

## 8. Protocol Assignment per Interface

| Interface | Protocol |
|-----------|----------|
| `bank_rd_mux_act.o_data[k]` → push port | always-valid in steady state |
| Row tail → `o_act_data[k]` to SA | valid/ready handshake (REQ-F-008) |
| `tile_ctrl_fsm.o_skew_drain_req` → drain_ctrl | level |
| status (empty/full) → tile_ctrl_fsm / AGU | level fan-out |

## 9. Storage Inventory

| Item | Bits | Type | Rationale |
|------|------|------|-----------|
| Shift chains (16 rows, depth 0..15) | 960 | FF (shift-register style) | Per REQ-A-011 + REQ-U-004 |
| Status aggregator | ~16 | FF | empty/full flags |
| **Total** | **~976 bits** | FF | Below SRAM threshold (≤4096) |

## 10. Signal Naming

`clk, rst_n, i_push_valid[15:0], i_push_data[15:0][7:0], i_pop_ready[15:0], o_pop_valid[15:0], o_pop_data[15:0][7:0], i_drain_req, o_skew_empty, o_skew_full[15:0]`.

Instances: `u_skew_row_fifo_0` ... `u_skew_row_fifo_15`, `u_drain_ctrl`.

## 11. REQ Traceability

| REQ | Section |
|-----|---------|
| REQ-F-005 ac1 (depth = row_idx) | §3 table |
| REQ-F-005 ac3 (drained at boundary) | §4.2 |
| REQ-F-005 ac4 (no overflow) | §5 |
| REQ-F-005 ac5 (no underflow) | §5 |
| REQ-F-008 (valid/ready) | §8 |
| REQ-A-011 (reg-array) | §9 |
| REQ-U-004 (shift register choice) | §2 |
