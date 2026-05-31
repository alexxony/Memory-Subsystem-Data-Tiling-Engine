# Phase 4 RTL Design & Verification Report

**Date:** 2026-05-31  
**Status:** COMPLETE  
**Engineer:** alexxony

---

## 1. RTL Modification Summary

### 1.1 Elastic Skid Buffer — `skew_fifo_act.sv` / `skew_fifo_wgt.sv`

**Root cause of original bug:**  
The skew FIFO was implemented as a rigid shift-register chain (lane `i` has exactly `i` cycles of inherent delay). The upstream SRAM has 1-cycle registered read latency. When the AGU stalled (due to `skew_full`), one in-flight datum was already propagating through the SRAM pipeline and arrived at the FIFO input 1 cycle later (`i_push_valid=1`). The rigid chain had no capacity to absorb it, causing silent data overwrite at stage 0. This led to occupancy counter desynchronization and permanent deadlock for M ≥ 4.

**Fix implemented:**  
Per-lane 1-slot elastic skid buffer added at chain stage 0.

| Signal | Direction | Description |
|--------|-----------|-------------|
| `skid_vld_q[N]` | internal FF | Occupancy flag per lane |
| `skid_data_q[N][DATA_W]` | internal FF | Captured in-flight datum |
| `o_push_ready[N]` | output | Backpressure to AGU: 0 when skid occupied or drain active |

**Key logic:**

```systemverilog
// chain_accept: tail-valid guard (prevents shift-overwrite)
assign chain_accept_c[gi] = ~chain_vld_q[gi][L_DEPTH-1] | pop_en[gi];

// Skid capture: upstream push arrives when chain cannot accept
always_ff @(posedge clk or negedge rst_n)
  if (!skid_vld_q[gi] && i_push_valid[gi] && ~chain_accept_c[gi])
    skid_vld_q[gi] <= 1'b1;  // capture

// Backpressure output
assign o_push_ready[gi] = ~skid_vld_q[gi] & ~i_drain_req;
```

**Drain-phase fix:**  
`drain_flush_c` forces shift of data stranded at inner stages when `i_drain_req` is asserted and the tail stage is empty — prevents permanent stall during FSM S_DRAIN.

---

### 1.2 AGU Channel Masking — `agu.sv`

**Bug fixed:** AGU emitted addresses for inactive lanes (lane index ≥ tile_bound_M or tile_bound_N), causing spurious SRAM reads and skew FIFO pushes on lanes that were never part of the computation.

**Fix:**
```systemverilog
// Active lane masks based on tile dimensions
act_lane_mask[i] = (BOUND_W'(unsigned'(i)) < i_tile_bound_M);
wgt_lane_mask[i] = (BOUND_W'(unsigned'(i)) < i_tile_bound_N);

// Stall incorporates o_push_ready backpressure from skew FIFOs
assign stall = (|((i_skew_act_full | ~i_fifo_act_push_ready) & act_lane_mask)) |
               (|((i_skew_wgt_full | ~i_fifo_wgt_push_ready) & wgt_lane_mask));

// Address valid gated on stall
assign o_act_addr_valid = act_valid_q & {N{!stall}};
assign o_wgt_addr_valid = wgt_valid_q & {N{!stall}};
```

---

### 1.3 `bank_rd_mux_act` / `bank_rd_mux_wgt` — Combinational Passthrough

**Decision:** Originally implemented as 1-cycle registered FF. Reverted to combinational passthrough (`assign o_data = i_rdata`).  
**Rationale:** SRAM `sram_sp` already provides 1-cycle registered read output. Adding a second FF created 2-cycle total latency → 2 in-flight datums on stall → second datum overflowed 1-slot skid buffer → silent data loss for M ≥ 4.

---

## 2. AGU ↔ Skew FIFO Backpressure Integration

### 2.1 Signal Connectivity (verified in `tiling_engine_top.sv`)

```
skew_fifo_act.o_push_ready[N]  →  skew_act_push_ready[N]  →  agu.i_fifo_act_push_ready[N]
skew_fifo_wgt.o_push_ready[N]  →  skew_wgt_push_ready[N]  →  agu.i_fifo_wgt_push_ready[N]
```

All three stages confirmed wired in `tiling_engine_top.sv` lines 295–296, 396, 410.

### 2.2 Timing Analysis

```
Cycle T:   AGU issues SRAM CE (agu_act_valid = 1)
Cycle T+1: SRAM o_rdata valid (1-cycle registered read)
           bank_rd_mux passthrough → mux_act_valid = 1 (combinational)
           skew_fifo_act receives i_push_valid = 1
           If skid occupied: data captured, o_push_ready = 0
Cycle T+2: AGU sees i_fifo_act_push_ready = 0 → stall asserted
           AGU pipeline freezes (S1/S2 FFs hold, counters hold)
           No new SRAM CE issued
```

**Critical invariant:** With combinational `bank_rd_mux`, exactly 1 in-flight datum exists on stall assertion. The 1-slot skid buffer is sufficient to absorb it. The system is deadlock-free.

---

## 3. Debug Artifacts Removed

| File | Removed item |
|------|-------------|
| `rtl/skew_fifo_act/skew_fifo_act.sv` | `gen_dbg3` block — `$display("[ACT3]...")` |
| `rtl/agu/agu.sv` | `$display("[AGU_DEBUG]...")` |

Production RTL contains no simulation-only `$display` statements.
