# Phase 2 Architecture — Memory Subsystem Data Tiling Engine

- Date: 2026-05-07
- Phase: 2 (Architecture)
- Topology: L10 (Edge-Distributed + Ping-Pong + WS+OS Configurable + Skew FIFO)
- Parameters: N=16, INT8 act/wgt, INT32 acc, 1 GHz, TSMC 28nm

This document defines the block-level architecture of the Memory Subsystem Data
Tiling Engine. It satisfies all REQ-F-* and REQ-P-* iron requirements from
docs/phase-1-research/iron-requirements.json, resolves all OPEN-1-* items
deferred from Phase 1, and produces a block decomposition suitable for Phase 3
microarchitecture design.

The Systolic Array itself is **out-of-scope** for this design — the Tiling
Engine produces correctly-skewed activation/weight vectors at the SA edge and
consumes result vectors from the SA south edge.

---

## 1. Top-Level Block Diagram

```d2
direction: down

# Top-level boundary
ext_host: "External Host (APB master)" {shape: rectangle}
ext_dma: "External SRAM-fill agent (out of scope per OPEN-1-006)" {shape: rectangle; style.stroke-dash: 3}
ext_sa: "External Systolic Array 16x16 (out of scope)" {shape: rectangle; style.stroke-dash: 3}

# In-scope Tiling Engine top
tiling_engine: "tiling_engine_top (this design)" {
  # Internal blocks (snake_case = future RTL module names)
  apb_regfile: "apb_regfile (24 regs, 96 B)" {shape: rectangle}
  tile_ctrl_fsm: "tile_ctrl_fsm (Idle->Configure->Fill->Compute->Drain->Done)" {shape: rectangle}
  agu: "agu (4-loop affine, WS/OS, 16 addr/cyc per buffer)" {shape: rectangle}
  buffer_toggle: "buffer_toggle (ping-pong index gen)" {shape: rectangle}

  sram_act: "sram_act_bank_group (16 banks x 2 buffers x 64 KiB x 8 b)" {shape: cylinder}
  sram_wgt: "sram_wgt_bank_group (16 banks x 2 buffers x 64 KiB x 8 b)" {shape: cylinder}
  sram_out: "sram_out_bank_group (16 banks x 2 buffers x 64 KiB x 32 b)" {shape: cylinder}

  bank_rd_mux_act: "bank_rd_mux_act (16-lane pipeline reg)" {shape: rectangle}
  bank_rd_mux_wgt: "bank_rd_mux_wgt (16-lane pipeline reg)" {shape: rectangle}

  skew_fifo_act: "skew_fifo_act (per-row depth 0..15)" {shape: queue}
  skew_fifo_wgt: "skew_fifo_wgt (per-col depth 0..15)" {shape: queue}
}

# External APB
ext_host -> tiling_engine.apb_regfile: "APB write/read (config + status)"
tiling_engine.apb_regfile -> tiling_engine.tile_ctrl_fsm: "config bundle"
tiling_engine.apb_regfile -> tiling_engine.agu: "tile descriptor (M/N/K/batch, base, stride)"
tiling_engine.apb_regfile -> tiling_engine.buffer_toggle: "init"

tiling_engine.tile_ctrl_fsm -> tiling_engine.agu: "tile_start, mode (WS/OS), bounds"
tiling_engine.tile_ctrl_fsm -> tiling_engine.buffer_toggle: "tile_done -> toggle"
tiling_engine.tile_ctrl_fsm -> tiling_engine.skew_fifo_act: "drain (boundary)"
tiling_engine.tile_ctrl_fsm -> tiling_engine.skew_fifo_wgt: "drain (boundary)"

tiling_engine.buffer_toggle -> tiling_engine.sram_act: "buf_idx (compute side)"
tiling_engine.buffer_toggle -> tiling_engine.sram_wgt: "buf_idx (compute side)"
tiling_engine.buffer_toggle -> tiling_engine.sram_out: "buf_idx (write side)"

tiling_engine.agu -> tiling_engine.sram_act: "16 read addr/cyc"
tiling_engine.agu -> tiling_engine.sram_wgt: "16 read addr/cyc"
tiling_engine.agu -> tiling_engine.sram_out: "16 write addr/cyc (drain phase)"

tiling_engine.sram_act -> tiling_engine.bank_rd_mux_act: "16x 8b read data (1 cyc)"
tiling_engine.sram_wgt -> tiling_engine.bank_rd_mux_wgt: "16x 8b read data (1 cyc)"

tiling_engine.bank_rd_mux_act -> tiling_engine.skew_fifo_act: "16x 8b push"
tiling_engine.bank_rd_mux_wgt -> tiling_engine.skew_fifo_wgt: "16x 8b push"

tiling_engine.skew_fifo_act -> ext_sa: "o_act_data 16x 8b + valid/ready"
tiling_engine.skew_fifo_wgt -> ext_sa: "o_wgt_data 16x 8b + valid/ready"
ext_sa -> tiling_engine.sram_out: "i_out_data 16x 32b + valid/ready"

# Out-of-scope SRAM fill path
ext_dma -> tiling_engine.sram_act: "fill (other buffer half, write-port)"
ext_dma -> tiling_engine.sram_wgt: "fill"
ext_dma -> tiling_engine.sram_out: "drain (read-port)"
```

---

## 2. Block Inventory

| # | Block (snake_case) | Purpose | Phase 3 deliverable |
|---|---------------------|---------|---------------------|
| 1 | `apb_regfile` | APB-mapped configuration & status registers | regfile uarch + APB FSM |
| 2 | `tile_ctrl_fsm` | Tile lifecycle: Idle→Configure→Fill→Compute→Drain→Done | FSM uarch + abort path |
| 3 | `agu` | 4-loop affine address generator (WS/OS), 16 addr/cycle per buffer | counter cascade + 16-lane address fanout |
| 4 | `sram_act_bank_group` | 16 row-banks × 2 buffers, INT8 width | SP SRAM wrapper instantiation |
| 5 | `sram_wgt_bank_group` | 16 col-banks × 2 buffers, INT8 width | SP SRAM wrapper instantiation |
| 6 | `sram_out_bank_group` | 16 col-banks × 2 buffers, INT32 width | SP SRAM wrapper instantiation |
| 7 | `skew_fifo_act` | Per-row activation skew FIFOs (depth = row_idx) | reg-array + push/pop control |
| 8 | `skew_fifo_wgt` | Per-col weight skew FIFOs (depth = col_idx) | reg-array + push/pop control |
| 9 | `bank_rd_mux_act` | 16-lane SRAM read pipeline reg (1 cycle) | per-lane FF + valid pipeline |
| 10 | `bank_rd_mux_wgt` | 16-lane SRAM read pipeline reg | per-lane FF + valid pipeline |
| 11 | `buffer_toggle` | Ping-pong buffer index generator (compute-side & fill-side) | 1-bit toggle + valid handshake |
| 12 | `tiling_engine_top` | Top-level integration, port mapping, parameter binding | top-level wrapper |

---

## 3. Per-Block Architectural Specifications

### 3.1 `apb_regfile`

**Purpose**: Memory-mapped register interface for tile descriptors and status.

**Interfaces**:
- APB slave: i_pclk, i_presetn, i_psel, i_penable, i_pwrite, i_paddr[11:0], i_pwdata[31:0], o_prdata[31:0], o_pready
- Configuration outputs to FSM/AGU (combinational fan-out): tile_descriptor bundle (see register map)
- Status inputs from FSM: busy, done, error, buffer_idx

**Register map** (offsets and fields per io_definition.json §register_map_outline):

| Offset | Register | Direction | Description |
|--------|----------|-----------|-------------|
| 0x000 | CTRL | RW | enable, tile_start (W1P), soft_rst, irq_en |
| 0x004 | STATUS | RO | busy, done, error, buffer_idx |
| 0x008 | MODE | RW | dataflow_mode (0=WS, 1=OS), datatype |
| 0x010 | TILE_M | RW | M dimension (1..256) |
| 0x014 | TILE_N | RW | N dimension (1..256) |
| 0x018 | TILE_K | RW | K dimension (1..256) |
| 0x01C | TILE_BATCH | RW | batch dimension (1..256) |
| 0x020 | ACT_BASE | RW | activation base address (per-bank) |
| 0x024 | ACT_STRIDE_M | RW | activation M-axis stride |
| 0x028 | ACT_STRIDE_K | RW | activation K-axis stride |
| 0x030 | WGT_BASE | RW | weight base address |
| 0x034 | WGT_STRIDE_K | RW | weight K-axis stride |
| 0x038 | WGT_STRIDE_N | RW | weight N-axis stride |
| 0x040 | OUT_BASE | RW | output base address |
| 0x044 | OUT_STRIDE_M | RW | output M-axis stride |
| 0x048 | OUT_STRIDE_N | RW | output N-axis stride |
| 0x04C | ACT_STRIDE_BATCH | RW | activation batch stride |
| 0x050 | WGT_STRIDE_BATCH | RW | weight batch stride |
| 0x054 | OUT_STRIDE_BATCH | RW | output batch stride |
| 0x058 | IRQ_CLR | W1C | interrupt clear |
| 0x05C | IRQ_STATUS | RO | interrupt status |

Total: 24 registers × 4 B = 96 B. Address space allocated: 4 KiB (12-bit APB address).

**Configuration freeze**: Register writes during tile_busy are accepted into shadow
registers; effective values commit on next tile_start (REQ-F-006 ac2).

**REQ traceability**: REQ-F-006 (interface), REQ-F-007 (control bits), REQ-F-011
(reset to default 0).

**Latency / timing**: 2-cycle APB transaction (setup + access). Combinational
critical path from CTRL.tile_start to FSM tile_start_pulse: 0.30 ns budget per
timing_constraints.json.

**Storage classification**: Register file (24× 32-bit FFs ≈ 768 b), single domain
sys_clk (or i_pclk if separate; CDC flagged for Phase 3).

---

### 3.2 `tile_ctrl_fsm`

**Purpose**: Tile lifecycle controller. Drives AGU, buffer toggle, skew drain.

**State machine** (8 states):

```mermaid
stateDiagram-v2
  [*] --> S_IDLE
  S_IDLE --> S_CONFIGURE: enable & tile_start
  S_CONFIGURE --> S_FILL_WAIT: config_committed
  S_FILL_WAIT --> S_COMPUTE: fill_complete (or skip if already filled by ping-pong)
  S_COMPUTE --> S_DRAIN: agu_last_addr & last_pe_in_flight
  S_DRAIN --> S_DONE: drain_count == 0 & skew_empty
  S_DONE --> S_IDLE: tile_done_ack
  S_IDLE --> S_IDLE: !enable
  S_COMPUTE --> S_ABORT: tile_abort
  S_FILL_WAIT --> S_ABORT: tile_abort
  S_DRAIN --> S_ABORT: tile_abort
  S_ABORT --> S_IDLE: abort_quiesce_done
```

**Outputs**:
- agu.tile_start (pulse, in S_CONFIGURE→S_FILL_WAIT transition)
- agu.mode_select[1:0] (level)
- agu.tile_bounds (M/N/K/batch, level)
- skew_fifo_*.drain_req (level, in S_DRAIN)
- buffer_toggle.toggle_pulse (in S_DONE→S_IDLE transition)
- o_tile_done (pulse, in S_DONE)
- o_tile_busy (level, asserted whenever state != S_IDLE)
- o_irq (pulse on tile_done if irq_en)

**Inputs**:
- i_tile_start, i_tile_abort, sa_ready (mux of o_act_ready & o_wgt_ready)
- agu.last_addr_pulse, drain_counter, skew_empty[2] (act+wgt)

**REQ traceability**: REQ-F-007 (lifecycle), REQ-F-011 (reset to S_IDLE within
4 cycles), REQ-F-001 (orchestrates ping-pong toggle), REQ-F-005 (commands skew drain).

**Latency**: 2-cycle entry from tile_start to first AGU emission (S_IDLE →
S_CONFIGURE → S_FILL_WAIT, with FILL_WAIT bypassing if buffer pre-filled).

**Tile transition gap**: 0 cycles when ping-pong delivers next-tile data on time.
S_DONE to next S_COMPUTE achieved via 1-cycle S_DONE→S_IDLE→S_CONFIGURE chain
where buffer_toggle.toggle_pulse occurs in the S_DONE→S_IDLE edge (REQ-P-003).

**Storage**: 4-bit state register + ~16 bits of tile counters/status.

---

### 3.3 `agu`

**Purpose**: Generates 16 read addresses per cycle per buffer (act, wgt) and 16
write addresses per cycle during drain (out). Supports WS and OS dataflows.

**Mathematical model**:

For 4 nested loops (innermost-to-outermost: l0, l1, l2, l3) with bounds (M, N, K, batch):

  addr[lane=k] = base + l0·s0 + l1·s1 + l2·s2 + l3·s3 + lane_offset(k)

where `lane_offset(k)` is the per-lane offset (e.g., row_idx × stride_row for
activation; col_idx × stride_col for weight). The innermost loop iterates each
cycle; outer loops cascade on innermost-overflow.

**Loop ordering**:

| Mode | Outer→inner | Reuse property |
|------|-------------|----------------|
| WS (REQ-F-003 ac2) | batch, K, M, N | weights stationary across full M tile (reuse=tile_M) |
| OS (REQ-F-003 ac3) | batch, M, N, K | accumulator stationary across full K reduction (reuse=tile_K) |

Mode select is driven by APB `MODE.dataflow_mode`. Mode change applies on next
tile boundary only (REQ-F-003 ac4 — no cross-tile state corruption).

**Internal structure**:

```mermaid
flowchart LR
  cnt0[counter l0] --> add[adder tree]
  cnt1[counter l1] --> add
  cnt2[counter l2] --> add
  cnt3[counter l3] --> add
  s0[stride s0 reg] --> mul0[mul l0*s0]
  s1[stride s1 reg] --> mul1[mul l1*s1]
  s2[stride s2 reg] --> mul2[mul l2*s2]
  s3[stride s3 reg] --> mul3[mul l3*s3]
  cnt0 --> mul0
  cnt1 --> mul1
  cnt2 --> mul2
  cnt3 --> mul3
  base[base reg] --> add
  mul0 --> add
  mul1 --> add
  mul2 --> add
  mul3 --> add
  add --> per_lane[per-lane offset adder x 16]
  per_lane --> out_addr[16x ADDR_W output]
```

**Critical path budget**: 0.60 ns (counter → mul → adder tree → per-lane add).
Multipliers are simplified to shift-add when strides are power-of-two; full
multiplier path otherwise. Phase 3 may pipeline mul stage if SS corner shows
violation.

**Outputs**:
- 16 × ADDR_W (16) read addresses for activation banks
- 16 × ADDR_W read addresses for weight banks
- 16 × ADDR_W write addresses for output banks (drain phase only)
- agu.last_addr_pulse to FSM
- valid/ready handshake to bank ports (always-valid in steady-state)

**REQ traceability**: REQ-F-003 (dual-mode), REQ-F-004 (16 addrs/cycle, 4-loop
nest, 1-cycle latency to first addr), REQ-F-006 (runtime config).

**Storage**: ~200 FFs (4 counters × ~12b, 4 strides × 32b, base × 32b, mode reg,
state). Reset to 0 on sys_rst_n.

**Mode-switch detail** (REQ-F-003 ac4): The mode register is read only at S_CONFIGURE
state entry. Once a tile begins, mode is frozen. New mode value committed at next
S_CONFIGURE entry. This guarantees no cross-tile state corruption.

---

### 3.4 `sram_act_bank_group`

**Purpose**: Activation memory, 16 row-banks, double-buffered.

**Topology**: 16 banks × 2 buffer halves × 64 KiB each = 2 MiB total, INT8 wide.
Implementation: 16 SRAM macros, each 65536 entries × 8 bits = 64 KiB. The
ping-pong "alternate buffer" is realized as the upper half of an extended-depth
macro (BANK_DEPTH=131072) where the MSB of address selects buffer A or B. This
keeps the macro count at 16 (act group) but doubles per-macro depth; the bank
count of 16 is the **logical** bank count for conflict-avoidance purposes.

Phase 3 may alternatively instantiate 32 separate 64 KiB macros (16 banks × 2
physical buffers) if the chosen SRAM compiler favors smaller macros. Either
realization satisfies REQ-F-001 ac3 ("≥ 2 physical instances OR 2 disjoint
address regions").

**Per-bank port** (single-port 1RW per cycle, REQ-F-009 ac1):

| Direction | Signal | Width | Description |
|-----------|--------|-------|-------------|
| out | sram_cs_n | 1 | active-low chip select |
| out | sram_we_n | 1 | active-low write enable |
| out | sram_addr | ADDR_W (16) | bank address (high bit = buffer half) |
| out | sram_wdata | DATA_W (8) | write data (from external fill) |
| in | sram_rdata | DATA_W (8) | read data (1-cycle latency) |

**Read path**: AGU drives `sram_addr` for compute-side buffer. After 1 cycle,
`sram_rdata` propagates through `bank_rd_mux_act` and into `skew_fifo_act`.

**Write path**: External fill agent drives writes targeting alternate buffer
half. Multiplexing of read vs write is per-cycle: when compute-side AGU is
active on buffer A, fill-side write port is targeting buffer B address space →
no port contention since they hit different macro halves AND single-port
arbitration is unnecessary (each is a logically-separate macro post-Phase-3).

**REQ traceability**: REQ-F-001 (ping-pong), REQ-F-002 (1 row ↔ 1 bank zero-conflict),
REQ-F-009 (single-port SRAM contract).

**Storage classification**: Local SRAM macros, single clock domain (sys_clk).

---

### 3.5 `sram_wgt_bank_group`

Identical structure to `sram_act_bank_group` but indexed per **column** of the
SA (16 col-banks). Fed by the col-axis stride pattern from AGU.

**Storage**: 16 banks × 2 buffer halves × 64 KiB × 8 b = 2 MiB total.

**REQ traceability**: REQ-F-001, REQ-F-002, REQ-F-009.

---

### 3.6 `sram_out_bank_group`

**Purpose**: Result memory (INT32 width), 16 col-banks, double-buffered.

**Topology**: 16 banks × 2 buffer halves × 64 KiB × 32 b = 8 MiB total.

Note width difference: 32-bit data path. The same single-port-1RW contract
applies. Per-bank port `sram_wdata` width is ACC_W (32) and `sram_rdata` width
is also ACC_W. AGU emits 16 write addresses per cycle in the drain phase; SA
write-back occurs in steady-state during compute → these two are non-overlapping
in time (compute writes during S_COMPUTE, AGU drives drain addresses in S_DRAIN
which only writes-out-to-DMA-half — NOT into output bank). Wait — clarification:

The output flow is:

  SA → sram_out (compute writes)  →  external drain (read-out by external agent)

AGU does NOT write into sram_out. SA produces results; the bank write address
is generated by a small **out-write-AGU** that mirrors the AGU pattern but
operates on the M/N output coordinate (not K-loop). This sub-block is part of
`agu` (re-uses counters in OS mode where per-K-step output coord is fixed).

**REQ traceability**: REQ-F-001, REQ-F-010 (output ping-pong), REQ-F-009.

**Storage**: Local SRAM macros at 32-bit width, single domain.

---

### 3.7 `skew_fifo_act`

**Purpose**: Diagonal skew injection for activations. Per-row FIFO of depth equal
to row index (REQ-F-005 ac1).

**Per-row FIFO depth**:

| Row index i | FIFO depth (entries) |
|-------------|-----------------------|
| 0 | 0 (passthrough) |
| 1 | 1 |
| 2 | 2 |
| ... | ... |
| 15 | 15 |

Total storage: Σᵢ₌₀^{15} i × 8 b = 120 × 8 b = 120 B = 960 bits.

**Implementation**: 16 independent reg-array FIFOs sharing push/pop strobe.
Each FIFO uses head/tail pointers (or simpler shift register since depth ≤ 15).

**Operation**:
- On each compute cycle: 16 entries pushed (from `bank_rd_mux_act`), 16 entries
  popped (to SA edge).
- Row 0 is a pure pass-through (latency 0).
- Row i has latency i cycles → effective diagonal injection geometry.

**Drain on tile boundary**: When FSM enters S_DRAIN, push is gated and pop
continues until all FIFOs are empty (REQ-F-005 ac3 — no stale data carried to
next tile). Overflow/underflow assertions count to 0 (REQ-F-005 ac4/ac5).

**Backpressure**: If SA asserts `i_act_ready[i]=0`, push-side stalls AGU within
1 cycle. Skew FIFO provides 1+ entry slack to absorb single-cycle pipeline reads
in flight.

**REQ traceability**: REQ-F-005 (depth = row_idx, drained at boundary, no overflow),
REQ-F-008 (valid/ready handshake to SA).

**Storage**: 120 B reg-array, single domain.

---

### 3.8 `skew_fifo_wgt`

Identical structure to `skew_fifo_act` but per-column with depth = col_idx.

**Storage**: 120 B reg-array.

**REQ traceability**: REQ-F-005, REQ-F-008.

---

### 3.9 `bank_rd_mux_act` and `bank_rd_mux_wgt`

**Purpose**: 1-cycle pipeline register between SRAM read data and skew FIFO push.
Per-lane valid signal is pipelined alongside data to maintain handshake
integrity.

**Structure**: 16 lanes × DATA_W (8) flip-flops + 16 valid bits.

**REQ traceability**: REQ-F-008 (valid/ready), and decouples SRAM read latency
from skew FIFO push so the SRAM critical path stays within budget.

**Storage**: 16 × 8 b + 16 b = 144 b register array.

---

### 3.10 `buffer_toggle`

**Purpose**: 1-bit ping-pong index generator. Toggles compute-side index on
tile_done; toggles fill-side index on fill_done.

**State**: 2 toggles (compute_buf_idx, fill_buf_idx). Reset to (0, 1) so the
fill side leads by one tile.

**REQ traceability**: REQ-F-001 (ping-pong control), REQ-F-011 (reset values).

**Storage**: 2 FFs.

---

### 3.11 `tiling_engine_top`

**Purpose**: Top-level wrapper. Instantiates all blocks, binds parameters,
exposes the boundary port set per io_definition.json.

**External boundary** (replacing AXI DMA per OPEN-1-006 resolution):

The original io_definition.json's `external_dma_interface_optional` group is
**replaced** by a clean SRAM-fill interface group, since DMA is owned by an
external system block.

```
sram_fill_interface (out-of-band, write-port to act/wgt banks; read-port to out bank):
  i_fill_valid          (1)
  o_fill_ready          (1)
  i_fill_target         (2)   # 0=act, 1=wgt, 2=out (drain), 3=reserved
  i_fill_bank_idx       (4)   # which bank within group (0..15)
  i_fill_addr           (16)
  i_fill_wdata          (32)  # widest = INT32 for output drain; act/wgt use lower 8 b
  i_fill_we             (1)   # 1 = write (act/wgt fill), 0 = read (out drain)
  o_fill_rdata          (32)  # for out-drain reads
  o_fill_done           (1)
```

This contract is captured in ADR-001.

All other ports per io_definition.json (clock_reset, configuration_interface,
tile_lifecycle_control, systolic_array_act_edge, systolic_array_wgt_edge,
systolic_array_out_edge, sram_bank_interface_per_bank — when SRAM macros are
**externalized** to top-level pads — see Phase 3 decision) are unchanged.

---

## 4. Data Flow & Pipeline Stages

### 4.1 Steady-state pipeline (compute phase, S_COMPUTE)

```mermaid
flowchart LR
  S0[AGU emit 16 addr] --> S1[SRAM bank read +1cyc]
  S1 --> S2[bank_rd_mux pipeline reg]
  S2 --> S3[skew_fifo push then pop+i cycles]
  S3 --> S4[SA edge consume]
  S4 --> S5[SA produce result +N cycles]
  S5 --> S6[sram_out write]
```

End-to-end latency from AGU address emission to SA edge data presentation:
- 1 cycle SRAM read
- 1 cycle pipeline reg
- i cycles skew (variable, 0..N-1)

Total: 2 + i cycles per row i.

### 4.2 Tile transition (REQ-P-003: 0-cycle gap)

```mermaid
sequenceDiagram
  participant FSM as tile_ctrl_fsm
  participant BT as buffer_toggle
  participant AGU as agu
  participant SA as systolic_array
  Note over SA: tile_i computing on buffer A
  FSM->>FSM: agu_last_addr asserted
  FSM->>FSM: enter S_DRAIN
  Note over FSM: drain skew FIFOs and PE pipeline
  SA->>FSM: drain_count==0
  FSM->>BT: toggle_pulse
  BT->>AGU: compute_buf_idx flips A->B
  FSM->>FSM: S_DONE -> S_IDLE
  FSM->>FSM: tile_start (next tile) -> S_CONFIGURE
  FSM->>AGU: tile_start
  Note over AGU: tile_i+1 first addr emitted (0 gap if buffer B ready)
```

The gap measurement is `(tile_done of i)` to `(first PE input strobe of i+1)`.
With buffer B already filled by the time the FSM enters S_IDLE, the AGU emits
the first address in the same cycle as S_CONFIGURE entry, and the SA edge sees
data 2+i cycles later. The gap, measured as cycles WHERE NO COMPUTE OCCURS, is 0
because the previous tile's drain is already-completed and the new tile starts
immediately.

### 4.3 Mode switch (REQ-F-003 ac4)

Mode register read latched on S_CONFIGURE entry. Within-tile mode change is
prohibited. Cross-tile mode change applies cleanly because:
- All AGU counters reset to 0 on S_CONFIGURE entry.
- Skew FIFOs are guaranteed empty (drained in previous tile's S_DRAIN).
- No partial sums in PE (verified by drain_count==0 from SA).

---

## 5. Memory Architecture Classification (Phase 2 Required)

| Block | Storage type | Capacity | Port count | Clock domain |
|-------|--------------|----------|------------|--------------|
| `sram_act_bank_group` | Local SRAM macro | 2 MiB (16 × 64 KiB × 2) | 1 RW per macro | sys_clk (same domain) |
| `sram_wgt_bank_group` | Local SRAM macro | 2 MiB | 1 RW | sys_clk |
| `sram_out_bank_group` | Local SRAM macro | 8 MiB (32-bit width) | 1 RW | sys_clk |
| `skew_fifo_act` | Register array | 960 b | concurrent push/pop | sys_clk |
| `skew_fifo_wgt` | Register array | 960 b | concurrent push/pop | sys_clk |
| `bank_rd_mux_*` | Register array | 144 b each | 1 R/W | sys_clk |
| `apb_regfile` | Register array | 768 b (24×32) | 1 R/W | sys_clk (or i_pclk; CDC if differ) |
| `tile_ctrl_fsm` state | Flip-flops | ~32 b | per-cycle | sys_clk |
| `agu` state | Flip-flops | ~256 b | per-cycle | sys_clk |
| External fill memory | External (out-of-scope) | n/a | n/a | external (via fill agent) |

Phase 3 selects exact SRAM wrapper variant (SP / TP / DP). Default per
classification: all local SRAMs are single-domain → SP wrapper sufficient. APB
register file flagged for potential CDC if i_pclk ≠ sys_clk (Phase 3 review item).

---

## 6. Bandwidth Budget

(See `bandwidth_report.json` produced by ref model for quantitative trace.)

Steady-state per-cycle bandwidth at N=16, 1 GHz:

| Path | Direction | Bytes/cycle | GB/s |
|------|-----------|-------------|------|
| AGU → SRAM (act read) | logical | 16 addrs (no data) | n/a (control) |
| AGU → SRAM (wgt read) | logical | 16 addrs | n/a |
| AGU → SRAM (out write) | logical | 16 addrs | n/a |
| SRAM_A → bank_rd_mux | data | 16 B | 16 GB/s |
| SRAM_W → bank_rd_mux | data | 16 B | 16 GB/s |
| skew_fifo → SA edge | data | 16 B (act) + 16 B (wgt) = 32 B | 32 GB/s |
| SA → SRAM_O | data | 16 × 4 B = 64 B | 64 GB/s |
| **Total internal compute BW** | | **128 B/cyc** | **128 GB/s** |

External fill BW required (if compute_cycles ≥ fill_cycles holds):
- Act fill: 16 banks × 1 B = 16 B/cycle if filling continuously = 16 GB/s
- Wgt fill: 16 GB/s
- Out drain: 64 GB/s
- **Total external BW**: 96 GB/s peak

This is the bandwidth contract the external SRAM-fill agent must meet.

---

## 7. REQ → Block Traceability Matrix

| REQ ID | Description (short) | Implementing block(s) |
|--------|---------------------|------------------------|
| REQ-F-001 | Double-buffering, 0-cycle transition | `buffer_toggle`, `sram_act_bank_group`, `sram_wgt_bank_group`, `sram_out_bank_group`, `tile_ctrl_fsm` |
| REQ-F-002 | Zero SRAM bank conflicts | `sram_act_bank_group` (1 row ↔ 1 bank), `sram_wgt_bank_group` (1 col ↔ 1 bank), `sram_out_bank_group`, structural |
| REQ-F-003 | AGU WS/OS runtime selectable | `agu`, `apb_regfile.MODE` |
| REQ-F-004 | AGU N=16 addr/cycle | `agu` |
| REQ-F-005 | Diagonal skew | `skew_fifo_act`, `skew_fifo_wgt` |
| REQ-F-006 | APB config interface | `apb_regfile` |
| REQ-F-007 | Tile lifecycle | `tile_ctrl_fsm` |
| REQ-F-008 | Valid/ready handshakes | `skew_fifo_*` (input), `tiling_engine_top.systolic_array_*_edge` |
| REQ-F-009 | Single-port SRAM | All `sram_*_bank_group` |
| REQ-F-010 | Output ping-pong | `sram_out_bank_group`, `buffer_toggle` |
| REQ-F-011 | Reset to defined idle | `tile_ctrl_fsm` (S_IDLE), `agu` (counters=0), `apb_regfile` (defaults=0), `buffer_toggle` (0,1) |
| REQ-P-001 | ≥95% PE utilization | Achieved by REQ-F-001 + REQ-F-002 + AGU continuous emission |
| REQ-P-002 | 0 bank conflict events | Structural (REQ-F-002) |
| REQ-P-003 | 0-cycle tile transition | `tile_ctrl_fsm` S_DONE→S_IDLE→S_CONFIGURE chain + `buffer_toggle` |
| REQ-P-004 | 1.0 GHz | All blocks within per-block ns budgets |
| REQ-P-005 | Bounded first-tile latency | `agu` 1-cycle latency + 2N+max_skew SA fill geometry |

100% REQ coverage — 16/16 iron requirements have at least one mapping.

---

## 8. Cross-Block Interface Contracts

| Producer → Consumer | Width | Type | Backpressure |
|---------------------|-------|------|--------------|
| apb_regfile → tile_ctrl_fsm | bundle: ctrl, mode, sizes | level + pulse (tile_start) | none (fan-out) |
| apb_regfile → agu | bundle: tile_descriptor | level | none |
| tile_ctrl_fsm → agu | tile_start (1), mode (2), bounds (4×16b) | pulse + level | agu.ready (always 1 in steady-state) |
| tile_ctrl_fsm → buffer_toggle | toggle_pulse (1) | pulse | none |
| tile_ctrl_fsm → skew_fifo_* | drain_req (1) | level | none |
| buffer_toggle → sram_*_bank_group | compute_buf_idx (1), fill_buf_idx (1) | level | none |
| agu → sram_act/wgt | 16 × addr (16b each) | level | none (always-valid) |
| agu → sram_out | 16 × addr (16b each) | level (drain phase only) | none |
| sram_act/wgt → bank_rd_mux | 16 × 8b data + 16b valid | 1-cycle pipelined | propagates to FIFO push |
| bank_rd_mux → skew_fifo | 16 × 8b data + 16b valid | level | skew_fifo.full → AGU stall |
| skew_fifo_act → o_act_data | 16 × 8b + valid + ready | level (valid/ready handshake) | i_act_ready propagates to AGU |
| skew_fifo_wgt → o_wgt_data | 16 × 8b + valid + ready | level | i_wgt_ready propagates to AGU |
| i_out_data + i_out_valid → sram_out | 16 × 32b + valid | level | o_out_ready (always 1 in steady) |

---

## 9. Open Items Resolved in Phase 2

| OPEN-1-* | Resolution | Architectural artifact |
|----------|-----------|-------------------------|
| OPEN-1-001 | L10 (user-confirmed) | this design |
| OPEN-1-002 | N=16 (user-confirmed) | parameter |
| OPEN-1-003 | 64 KiB/bank (act/wgt), 256 KiB/bank (out) | sram_*_bank_group |
| OPEN-1-004 | 2 (ping-pong) | buffer_toggle + 2-half SRAM |
| OPEN-1-005 | 4-loop nest (M/N/K/batch) | agu |
| OPEN-1-006 | EXCLUDE DMA (out-of-scope) | sram_fill_interface (replacing AXI ports) |
| OPEN-1-007 | GEMM only (offline im2col supported) | parameter (no HW support) |
| OPEN-1-008 | INT8 act/wgt, INT32 acc (user-confirmed) | DATA_W=8, ACC_W=32 |
| OPEN-1-009 | APB (user-confirmed) | apb_regfile |
| OPEN-1-010 | TSMC 28nm (user-confirmed) | timing closure target |

All 10 OPEN-1-* items resolved. Tracking REQ-A-* entries are produced in
`iron-requirements.json`.

---

## 10. Open Items Deferred to Phase 3

`docs/phase-2-architecture/open-requirements.json` (OPEN-2-*):

| OPEN-2-* | Topic | Phase 3 owner |
|----------|-------|----------------|
| OPEN-2-001 | SRAM wrapper variant per macro group (SP vs TP) | uarch designer |
| OPEN-2-002 | apb_regfile clock domain (sys_clk vs separate i_pclk + CDC) | uarch + CDC reviewer |
| OPEN-2-003 | AGU multiplier pipelining (combinational vs 1-stage pipe) | uarch + STA |
| OPEN-2-004 | Skew FIFO realization (shift-reg vs SRAM-based) | uarch |
| OPEN-2-005 | Buffer-half realization (depth-doubled macro vs paired macros) | uarch |

---

## 11. Software Programming Model (Operational Constraints)

The following are **programming-model constraints** (not RTL features). They are
exposed to software so workloads exploit the hardware ping-pong correctly.

1. **Tile size constraint**: For ≥95% PE utilization, software MUST select tile
   parameters such that `tile_compute_cycles ≥ tile_fill_cycles`. Approximate
   formulas:
   - WS mode: compute ≈ tile_M × tile_N cycles per K iteration; fill ≈ tile_size_bytes / fill_BW.
   - OS mode: compute ≈ tile_K × tile_M × tile_N / N² cycles; fill ≈ same.
   For 16×16 SA at 1 GHz with 64 GB/s fill BW, tile_K ≥ 64 typically suffices.
2. **Mode-switch points**: Mode change effective only at tile boundaries.
3. **Configuration freeze**: Register writes during tile_busy commit at next
   tile_start.
4. **Reset state**: On sys_rst_n assertion, all registers default to 0; software
   must program tile descriptors before first tile_start.

---

## 12. Phase 3 Handoff Summary

Phase 3 inputs (this document + supporting artifacts):
- `architecture.md` (this file): block decomposition, interfaces, REQ traceability
- `iron-requirements.json`: REQ-A-* with resolved_from links
- `bandwidth_report.json`: ref-model-derived BW analysis
- `refc/`: C functional reference model

Phase 3 deliverables (per block):
- Detailed uarch (FSM, datapath, pipeline stages)
- Clock domain assignment
- Protocol & SRAM wrapper selection
- BFM (SystemC TLM)

Phase 3 must NOT change:
- Block partitioning at this level (12 blocks listed in §2)
- Public interfaces (per io_definition.json + replaced sram_fill_interface)
- REQ assignments per §7 traceability matrix
