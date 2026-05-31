# Memory Subsystem Data Tiling Engine — Design Note (Overview)

- Date: 2026-05-31
- Phase: 6 (Design Review & Documentation)
- Author: Phase 6 Design Note Writer
- Documents: this overview + `design-note-modules.md` (per-module) + `design-note-appendix.md` (verification evidence)
- Source RTL: `rtl/*/*.sv` (11 design modules + `sram_sp` common wrapper)

## 1. Purpose & Scope

The Tiling Engine is a memory subsystem and address-generation front-end that feeds a 16×16 systolic array (SA) performing INT8×INT8→INT32 GEMM. It owns:

- Double-buffered on-chip SRAM for activations (ACT), weights (WGT), and outputs (OUT)
- A 4-loop (M/N/K/batch) address generator (AGU) supporting weight-stationary (WS) and output-stationary (OS) dataflows
- Diagonal skew FIFOs that delay each SA edge row/column by its index, so data enters the systolic array on the correct wavefront
- A tile-lifecycle FSM, an APB configuration register file, and a ping-pong buffer index generator

The systolic array itself is **out of scope** (external); this engine drives its west (ACT), north (WGT), and south (OUT write-back) edges.

## 2. System Architecture (WHY this structure)

```d2
direction: right
apb: APB Host
apb -> regfile: config [32b]
regfile: apb_regfile (shadow-commit)
fsm: tile_ctrl_fsm (8-state)
regfile -> fsm: enable / tile_start / mode
regfile -> agu: bounds / bases / strides
fsm -> agu: tile_start / mode / drain_req
agu: agu (S0/S1/S2 pipeline)
agu -> sram_act: act_addr / ce
agu -> sram_wgt: wgt_addr / ce
agu -> sram_out: out_waddr
sram_act: sram_act_bank_group
sram_wgt: sram_wgt_bank_group
sram_out: sram_out_bank_group
sram_act -> mux_act: rdata [8b×16]
sram_wgt -> mux_wgt: rdata [8b×16]
mux_act: bank_rd_mux_act (comb)
mux_wgt: bank_rd_mux_wgt (comb)
mux_act -> skew_act: data / valid
mux_wgt -> skew_wgt: data / valid
skew_act: skew_fifo_act (per-row delay)
skew_wgt: skew_fifo_wgt (per-col delay)
skew_act -> sa_w: o_sa_act (west edge)
skew_wgt -> sa_n: o_sa_wgt (north edge)
sa_s: SA south edge
sa_s -> sram_out: out_data / valid
skew_act -> agu: o_push_ready (backpressure)
skew_wgt -> agu: o_push_ready (backpressure)
toggle: buffer_toggle
fsm -> toggle: toggle_pulse
toggle -> sram_act: compute/fill idx
toggle -> sram_wgt: compute/fill idx
toggle -> sram_out: compute/fill idx
```

**WHY this decomposition:**
- **AGU separated from SRAM**: address generation is timing-critical (4-loop counter cascade + adder tree at 1 GHz). Isolating it into a 3-stage pipeline lets the SRAM banks stay simple single-port macros.
- **bank_rd_mux as a thin combinational layer**: the SRAM wrapper already registers reads (1-cycle). The mux carries data + a latency-compensated valid into the skew FIFO without adding a second register stage (a second stage caused a fatal skid-buffer overflow — see modules doc, bank_rd_mux WHY).
- **Skew FIFOs between SRAM and SA**: the systolic array requires each row/column to arrive delayed by its index. A per-row shift-register chain of depth = row index realizes this exactly, with a 1-slot elastic skid to absorb the SRAM read-latency bubble under backpressure.
- **Single clock domain**: the entire engine runs on `clk` (== `sys_clk`, REQ-U-002). No asynchronous crossings exist by design.

## 3. Data & Control Flow (HOW it connects)

```mermaid
flowchart LR
  CFG[APB write config] --> COMMIT[shadow→main commit<br/>on S_CONFIGURE]
  COMMIT --> FILL[S_FILL_WAIT:<br/>fill inactive buffer half]
  FILL --> COMPUTE[S_COMPUTE:<br/>AGU emits N addr/cycle]
  COMPUTE --> READ[SRAM 1-cyc read]
  READ --> MUX[bank_rd_mux comb passthrough]
  MUX --> SKEW[skew FIFO per-row delay]
  SKEW --> SA[SA west/north edges]
  SA --> WB[SA south → sram_out write-back]
  COMPUTE -->|last addr| DRAIN[S_DRAIN:<br/>flush skew chains]
  DRAIN -->|skew empty + counter=0| DONE[S_DONE:<br/>toggle buffers, IRQ]
  DONE --> IDLE[S_IDLE]
  SKEW -. o_push_ready .-> COMPUTE
```

**Control:** `tile_ctrl_fsm` sequences the tile lifecycle. **Data:** AGU addresses → SRAM read → mux → skew → SA. **Backpressure:** skew `o_push_ready` feeds back to the AGU `stall`, which freezes the entire AGU pipeline and masks output valids in the **same cycle** (no 1-cycle slip).

## 4. Clock & Reset Architecture

| Aspect | Value | Rationale |
|--------|-------|-----------|
| Clock domains | 1 (`clk` == `sys_clk`) | REQ-U-002; eliminates all CDC |
| Reset | `rst_n`, active-low **async assert**, sync-deassert-by-convention | REQ-F-011; every module resets to idle |
| Reset targets | FSM→S_IDLE, AGU→inactive, regfile→0, buffer_toggle→(compute=0, fill=1) | Disjoint ping-pong start |

**CDC status: trivially PASS — single clock domain, zero asynchronous crossings.** No synchronizers required; `rtl/common/sync_reset.sv` available but not needed for cross-domain (used only for reset conditioning). See appendix §A.3.

## 5. Mode Operations

| Mode | Encoding | Inner→Outer loop order | Weight emission |
|------|----------|------------------------|-----------------|
| WS (weight-stationary) | `2'b00` | N → M → K → batch | Gated: only when `l_M==0 && l_N==0` |
| OS (output-stationary) | `2'b01` | K → N → M → batch | Every cycle (`s1_wgt_gate=1`) |
| Reserved | `2'b10/11` | counters hold (safe) | — |

## 6. Module Inventory

| Module | Role | Lines | Detail |
|--------|------|------:|--------|
| `tiling_engine_top` | Structural integration of 11 sub-blocks | 417 | modules doc §M0 |
| `apb_regfile` | APB slave, shadow-commit config | 277 | §M1 |
| `tile_ctrl_fsm` | 8-state tile lifecycle | 141 | §M2 |
| `agu` | 4-loop addr gen, 3-stage pipeline | 281 | §M3 |
| `skew_fifo_act` | Per-row activation skew delay | 176 | §M4 |
| `skew_fifo_wgt` | Per-col weight skew delay | 142 | §M5 |
| `sram_act_bank_group` | 16×2 SP macros (ACT) | 113 | §M6 |
| `sram_wgt_bank_group` | 16×2 SP macros (WGT) | — | §M6 |
| `sram_out_bank_group` | 16×2 SP macros (OUT, 32b) | 83 | §M7 |
| `bank_rd_mux_act/wgt` | Comb read passthrough | 24 ea | §M8 |
| `buffer_toggle` | Ping-pong index gen | 30 | §M9 |
| `sram_sp` (common) | 1RW SRAM behavioral wrapper | 35 | §M10 |

Per-module WHY/HOW/WHAT-IF, I/O tables, FSM and timing diagrams are in `design-note-modules.md`. Verification evidence (lint, CDC, SVA, regression) is in `design-note-appendix.md`.

## 7. Verification Summary (pointers)

| Check | Status | Evidence |
|-------|--------|----------|
| Lint (verilator --lint-only) | CLEAN (0 err) | P4 gate; appendix §A.1 |
| CDC | PASS (single domain) | appendix §A.3 |
| SVA formal | 13 props PROVEN (6 act + 7 wgt) | appendix §A.4 |
| Top regression | ALL PASS (multi-seed + dim sweep) | appendix §A.5 |
| Unit tests | ALL PASS (5 modules) | appendix §A.6 |

See `sign-off_verdict.txt` for the tape-out readiness verdict.
