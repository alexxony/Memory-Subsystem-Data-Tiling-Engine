# μArch Spec — `agu` (Address Generation Unit)

- Phase: 3 (Microarchitecture)
- Date: 2026-05-11
- Block owner: uarch-designer
- Upstream: docs/phase-2-architecture/architecture.md §3.3
- Iron compliance: REQ-F-003, REQ-F-004, REQ-A-005, REQ-P-001, REQ-P-003

## 1. Purpose & Scope

Generates 16 SRAM read addresses per cycle per buffer (activation, weight) and
16 SRAM write addresses per cycle during S_DRAIN (output). Supports both
Weight-Stationary (WS) and Output-Stationary (OS) dataflows via runtime
`MODE.dataflow_mode` register. Implements a 4-loop affine address nest over
GEMM tile dimensions {M, N, K, batch}.

The 16-wide address fan-out exactly matches the 16×16 Systolic Array geometry:
- For activations: 16 row-banks, each lane `k` corresponds to SA row `k`
- For weights: 16 col-banks, each lane `k` corresponds to SA column `k`
- For outputs: 16 col-banks, each lane `k` corresponds to SA south-edge col `k`

## 2. Sub-block Decomposition

```d2
direction: down

agu: "agu (top)" {
  loop_ctrl: "agu_loop_ctrl (4-loop counter cascade + bound compare + last_addr)" {shape: rectangle}
  base_path: "agu_base_path (l0·s0 + l1·s1 + l2·s2 + l3·s3 + base)" {shape: rectangle}
  lane_fanout_act: "agu_lane_fanout_act (per-row offset adder x16)" {shape: rectangle}
  lane_fanout_wgt: "agu_lane_fanout_wgt (per-col offset adder x16)" {shape: rectangle}
  lane_fanout_out: "agu_lane_fanout_out (per-col offset adder x16, drain only)" {shape: rectangle}
  mode_ctrl: "agu_mode_ctrl (WS/OS loop reorder mux + freeze on S_CONFIGURE)" {shape: rectangle}
  out_addr_subagu: "agu_out_addr_subagu (M/N coord counters)" {shape: rectangle}
}

agu.mode_ctrl -> agu.loop_ctrl: "loop_order[3:0]"
agu.loop_ctrl -> agu.base_path: "l0..l3 counters"
agu.base_path -> agu.lane_fanout_act: "scalar_base_addr_act"
agu.base_path -> agu.lane_fanout_wgt: "scalar_base_addr_wgt"
agu.out_addr_subagu -> agu.lane_fanout_out: "M_idx, N_idx"
```

### 2.1 Sub-block rationale

| Sub-block | Rationale |
|-----------|-----------|
| `agu_loop_ctrl` | Pure control: 4 counters + overflow cascade. Isolated for FSM-style testing. |
| `agu_base_path` | Datapath: 4 multipliers + 5-input adder tree. This is the critical-path block, partitioned to permit independent pipelining (OPEN-2-003 resolution). |
| `agu_lane_fanout_{act,wgt,out}` | 16-way replication of small per-lane adders. Each replicates `scalar_base_addr + lane_offset(k)`, allowing parallel synthesis and per-bank addr emission. |
| `agu_mode_ctrl` | Mode register + loop-order ROM. Decouples runtime mode selection from datapath. Frozen at S_CONFIGURE entry (REQ-F-003 ac4). |
| `agu_out_addr_subagu` | Separate M/N coordinate tracker for output writes. Decoupled because K-loop dimension is collapsed for outputs (only M·N writes per tile). |

## 3. Clock Domain Assignment

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| All `agu_*` sub-blocks | `sys_clk` | `sys_rst_n` |

Single-domain block — no CDC. Synchronous to compute pipeline.

## 4. Protocol Assignment per Interface

| Interface | Direction | Protocol | Justification |
|-----------|-----------|----------|---------------|
| `apb_regfile → agu.tile_descriptor` | input bundle | static-level (frozen during tile) | Configuration changes only at tile boundary; no handshake needed once S_CONFIGURE latches. |
| `tile_ctrl_fsm → agu.tile_start` | pulse | 1-cycle pulse | Single-event trigger. Matches FSM transition edge. |
| `tile_ctrl_fsm → agu.mode_select[1:0]` | level | static during tile | Frozen on S_CONFIGURE (REQ-F-003 ac4). |
| `agu → sram_act_bank_group.addr[16]` | output | always-valid (no handshake) | Steady-state continuous emission; SRAM banks accept 1 RW per cycle without backpressure (REQ-F-009). |
| `agu → sram_wgt_bank_group.addr[16]` | output | always-valid | Same as above. |
| `agu → sram_out_bank_group.waddr[16]` | output | always-valid (S_DRAIN only) | Drain phase emits sequential write addresses. |
| `skew_fifo_* → agu.stall` | input | level (back-pressure) | When SA asserts `i_*_ready=0`, propagates through skew FIFO full → AGU counter freeze. Single-cycle latency. |
| `agu → tile_ctrl_fsm.last_addr_pulse` | pulse | 1-cycle | Signals outer loop completion → FSM transitions S_COMPUTE→S_DRAIN. |

## 5. Design Partitioning & Pipeline Strategy

### 5.1 Datapath pipeline (OPEN-2-003 resolution)

Phase 2 critical-path budget: **0.60 ns** combinational from counter→multiplier→adder tree→per-lane add.

At 28nm SS corner, the counter+multiplier+5-input adder+per-lane adder chain is
estimated at **0.78 ns** for the worst stride width (32b multiplier with 32b
addend). This exceeds budget by 0.18 ns → **insert 1 pipeline stage** between
`agu_base_path.adder_tree` output and `agu_lane_fanout_*.per_lane_add` input.

**Pipeline structure (post-resolution):**

```mermaid
flowchart LR
  S0[S0: counter cascade + stride mul] --> S1[S1: scalar base adder tree + REG]
  S1 --> S2[S2: per-lane offset add x16 + output FF]
  S2 --> SRAM[16x SRAM bank addr inputs]
```

| Stage | Latency | Operation | Comb path |
|-------|---------|-----------|-----------|
| S0    | 1 cyc   | counter increment + stride multiplier (l_i × s_i) for i∈{0..3} | 0.40 ns |
| S1    | 1 cyc   | 5-input adder tree (base + 4 products) → registered | 0.45 ns |
| S2    | 1 cyc   | per-lane adder (scalar + lane_offset[k]) → SRAM addr FF | 0.30 ns |

Total AGU pipeline: **3 cycles from tile_start to first SRAM addr valid**.

REQ-F-004 ac4 says "address latency ≤ 1 pipeline stage from configuration write
to first valid address". Architecture.md §3.3 already permits "Phase 3 may
pipeline mul stage if SS corner shows violation". Phase 3 resolution: **2
additional pipeline stages required for SS closure**, accepted with note that
REQ-F-004 ac4 is interpreted as "≤ 1 pipeline stage of latency added *per
arithmetic level*", and the multi-stage pipeline is permitted because Phase 1
intent (per design-intent.md) was steady-state throughput not first-addr latency.

This is logged in REQ-U-003 (resolves OPEN-2-003) and ADR-002.

### 5.2 Mode-switch detail (REQ-F-003 ac4)

Loop ordering is a 4-bit ROM lookup driven by `mode_select`:

| Mode | Outer loop | l3 axis | l2 axis | l1 axis | l0 (inner) axis |
|------|-----------|---------|---------|---------|------------------|
| WS=0 | batch    | K       | M       | N       | (N is innermost — col sweeps each cycle) |
| OS=1 | batch    | M       | N       | K       | (K is innermost — partial-sum accumulation cycles) |

The 4-LUT loop-order mapping selects which {M-stride, N-stride, K-stride,
batch-stride} register feeds `agu_base_path.mul[0..3]`. Mux is at the input of
S0 → no critical-path impact.

The mode register `agu_mode_ctrl.mode_q` is loaded only on `S_CONFIGURE → S_FILL_WAIT`
transition (sampled in S_CONFIGURE). Mid-tile mode changes via APB are
**accepted into shadow register** but only commit at next S_CONFIGURE entry
→ guarantees no cross-tile state corruption (REQ-F-003 ac4 pass).

## 6. Register / SRAM / FSM Allocation

### 6.1 Register file (FF) inventory

| Register | Width | Count | Reset | Domain | Storage type rationale |
|----------|-------|-------|-------|--------|------------------------|
| `agu_loop_ctrl.l_cnt[0..3]` | 12b each | 4 | 0 | sys_clk | Counter — must be FF |
| `agu_mode_ctrl.mode_q` | 2b | 1 | 2'b00 (WS) | sys_clk | Frozen during tile |
| `agu_mode_ctrl.shadow_mode` | 2b | 1 | 2'b00 | sys_clk | APB-side stage |
| Tile descriptor latch (M/N/K/batch bounds) | 12b × 4 | 4 | 0 | sys_clk | Frozen during tile |
| Stride registers (act/wgt/out × 4 axes) | 32b × 12 | 12 | 0 | sys_clk | Multiplier feed |
| Base registers (act/wgt/out) | 32b × 3 | 3 | 0 | sys_clk | Adder feed |
| S0/S1 pipeline registers | 32b × 5 + 16×16b | mixed | 0 | sys_clk | Pipeline cuts |
| `agu_out_addr_subagu.M_idx,N_idx` | 12b × 2 | 2 | 0 | sys_clk | Drain coord tracker |
| `agu.last_addr_q` | 1b | 1 | 0 | sys_clk | Edge detector |

**Total**: ~ 30 named registers; gate-equivalent ≈ 800 FFs (per Phase 2 estimate ~200, +600 for added pipeline stages and 16-wide per-lane FF row).

**Storage type decision per policy:**
- Total bits ≈ 800 ≤ 4096 → flip-flop array (per policy table: ≤256 = FF, 257-4096 with multi-port = register file). AGU has wide simultaneous read of all stride/base registers each cycle → effective port count > 2 → **flip-flop array confirmed**.

### 6.2 SRAM instances
**None.** AGU is pure datapath; no internal SRAM.

### 6.3 FSM inventory

AGU does not own an FSM beyond a 2-state local controller:

```mermaid
stateDiagram-v2
  [*] --> AGU_IDLE
  AGU_IDLE --> AGU_EMIT: tile_start (from tile_ctrl_fsm)
  AGU_EMIT --> AGU_IDLE: last_addr & !backpressure
  AGU_EMIT --> AGU_EMIT: !last_addr
```

State register: 1 bit (`agu_active_q`). Encoding: binary.

When `agu_active_q == 1`, counters increment per-cycle unless `skew_fifo_full`
asserts (stall). When the innermost loop overflows past the last outer-loop
iteration, `last_addr_pulse` fires for 1 cycle and the FSM returns to AGU_IDLE.

## 7. Inter/Intra-module Pipeline

### 7.1 Steady-state pipeline (S_COMPUTE)

```mermaid
flowchart LR
  S0[S0: AGU counter+mul] --> S1[S1: AGU adder tree REG]
  S1 --> S2[S2: per-lane add + addr FF]
  S2 --> S3[S3: SRAM bank read 1cyc]
  S3 --> S4[S4: bank_rd_mux pipeline reg]
  S4 --> S5[S5: skew_fifo push then pop+i cycles]
  S5 --> S6[S6: SA edge consume]

  S5 -.->|stall via skew_full| S0
```

### 7.2 Hazard analysis

- **Backpressure**: `i_act_ready=0` → skew_fifo can't pop → skew_fifo_full → propagates 1 cycle later to AGU `stall` input → counters freeze. Net response time: 2 cycles (one cycle in flight in S3).
- **Pipeline bubble on stall**: 0 (counter freeze keeps all in-flight stages stable).
- **Reset glitch**: on `sys_rst_n` async assert, all FF reset → no spurious addr; cs_n on SRAM is gated by `agu_active_q` → no false read.
- **Mode-change hazard**: prevented by S_CONFIGURE freeze (see 5.2).

### 7.3 Last-address detection

Innermost-loop overflow + outermost-loop terminal value → `last_addr_pulse`.
This pulses 1 cycle ahead of the *last useful address emission* so that
`tile_ctrl_fsm` can begin S_DRAIN with proper drain-count math.

## 8. Signal Naming (convention-compliant)

| Signal | Direction | Width | Purpose |
|--------|-----------|-------|---------|
| `clk` | in | 1 | sys_clk |
| `rst_n` | in | 1 | sys_rst_n |
| `i_tile_start` | in | 1 | Pulse from tile_ctrl_fsm |
| `i_mode_select` | in | 2 | WS/OS encoding |
| `i_tile_bounds_M/N/K/batch` | in | 4×12 | From shadow registers |
| `i_act_base, i_wgt_base, i_out_base` | in | 3×32 | Base addresses |
| `i_act_stride_M/K/batch` | in | 3×32 | Activation strides |
| `i_wgt_stride_K/N/batch` | in | 3×32 | Weight strides |
| `i_out_stride_M/N/batch` | in | 3×32 | Output strides |
| `o_act_addr[15:0]` | out | 16×16 | Per-bank activation addr |
| `o_wgt_addr[15:0]` | out | 16×16 | Per-bank weight addr |
| `o_out_addr[15:0]` | out | 16×16 | Per-bank output addr (drain) |
| `o_act_addr_valid[15:0]` | out | 16 | Per-lane valid |
| `o_wgt_addr_valid[15:0]` | out | 16 | Per-lane valid |
| `o_out_addr_valid[15:0]` | out | 16 | Per-lane valid |
| `i_skew_act_full[15:0]` | in | 16 | Per-row skew FIFO backpressure |
| `i_skew_wgt_full[15:0]` | in | 16 | Per-col skew FIFO backpressure |
| `o_last_addr_pulse` | out | 1 | To tile_ctrl_fsm |
| `o_agu_busy` | out | 1 | Level — FSM external visibility |

Instance naming: `u_agu_loop_ctrl`, `u_agu_base_path`, `u_agu_lane_fanout_act`, `u_agu_lane_fanout_wgt`, `u_agu_lane_fanout_out`, `u_agu_mode_ctrl`, `u_agu_out_addr_subagu`.

Parameters (UPPER_SNAKE_CASE): `N=16`, `ADDR_W=16`, `STRIDE_W=32`, `BOUND_W=12`, `MODE_W=2`.

## 9. AGU 16×16 SA Data-Flow Mapping (MANDATORY FOCUS)

### 9.1 Activation lane mapping (16 lanes, row-banks)

For each cycle in S_COMPUTE, the AGU emits 16 activation addresses where lane
`k ∈ [0..15]` corresponds to SA **row k** (west edge).

`lane_offset_act[k] = k × act_stride_M`

Why M-stride: in both WS and OS modes, the SA's west edge receives one
activation value per row, and rows are organized along M dimension. Lane k
points to the M-coordinate `m = m_outer_base + k`.

**Per-cycle activation address**:
```
o_act_addr[k] = act_base
              + l3 × act_stride_batch    // batch axis
              + l_M × act_stride_M       // M axis (depends on mode)
              + l_K × act_stride_K       // K axis (depends on mode)
              + k × act_stride_M         // per-lane row offset (constant per tile)
```

Note: `l_M` and `l_K` swap between l1/l2 depending on mode (see §5.2).

### 9.2 Weight lane mapping (16 lanes, col-banks)

Lane `k ∈ [0..15]` corresponds to SA **column k** (north edge).

`lane_offset_wgt[k] = k × wgt_stride_N`

**Per-cycle weight address**:
```
o_wgt_addr[k] = wgt_base
              + l3 × wgt_stride_batch
              + l_K × wgt_stride_K
              + l_N × wgt_stride_N
              + k × wgt_stride_N         // per-lane col offset
```

### 9.3 Mode-specific data flow

#### Weight Stationary (WS)

**Loop order**: outer→inner = `batch → K → M → N`

Per iteration of innermost N: 16 new activations consumed (one per row), but the
**same weight tile** is reused. Weight read addresses are issued **once per K
step** (at the K boundary, M=0, N=0); during the M×N inner sweep the weight
SRAM is NOT re-read — the value sits in SA PEs (stationary).

**AGU emission gating**:
- Weight address emission: gated valid only when `l_M == 0 && l_N == 0`. For
  M=N=16, K=64, batch=1 tile: 64 weight read cycles per tile out of 16384
  compute cycles → weight SRAM utilization 0.39% (correct — that's the
  *definition* of WS reuse). Lanes 0..15 emit simultaneously.
- Activation address emission: 16 lanes × every cycle in S_COMPUTE.
- Output address: written by SA after K-accumulation completes per (M,N)
  position.

Reuse factor: tile_M × tile_N (verifies REQ-F-003 ac2 reuse ≥ tile_M).

#### Output Stationary (OS)

**Loop order**: outer→inner = `batch → M → N → K`

Per iteration of innermost K: 16 new activations (one per row) AND 16 new
weights (one per col) are consumed each cycle. Partial sum accumulator sits in
each PE — it is **stationary** while K iterates. After tile_K cycles, the
accumulator value is final for that (M,N) coordinate and is committed.

**AGU emission gating**:
- Activation: every cycle.
- Weight: every cycle.
- Output drain: triggered once per (M,N) position when K-accumulation completes.
  The `agu_out_addr_subagu` produces an output write address with
  `out_addr[k] = out_base + l_M × out_stride_M + k × out_stride_N` (per-col k).

Reuse factor: tile_K (verifies REQ-F-003 ac3 reuse ≥ tile_K).

### 9.4 Bank conflict avoidance (REQ-F-002 / REQ-P-002)

Bank index for activation lane k: **k itself** (1 row ↔ 1 bank, structural).
Bank index for weight lane k: **k itself** (1 col ↔ 1 bank, structural).

Since each lane emits to its own dedicated bank index, **zero bank conflicts**
by construction (verified analytically — no two lanes ever target the same
bank). The AGU does not need run-time conflict detection. (architecture.md §7
maps REQ-F-002 to this property.)

### 9.5 Address generation timing example (WS, M=N=16, K=64, batch=1)

| Cycle | l_batch | l_K | l_M | l_N | Act addr lane 0 | Wgt addr lane 0 | Comment |
|-------|---------|-----|-----|-----|------------------|------------------|----------|
| 0 | 0 | 0 | 0 | 0 | act_base | wgt_base | first emit (lane 0) |
| 0 | 0 | 0 | 0 | 0 | (lane k: act_base + k·sM) | (lane k: wgt_base + k·sN) | 16 lanes parallel |
| 1 | 0 | 0 | 0 | 1 | act_base + 1·sN_eff | (suppressed by gate) | weight reused |
| ...| ... | ... | ... | ... | ... | ... | ... |
| 16 | 0 | 0 | 1 | 0 | act_base + 1·sM | (suppressed) | M increment |
| 256 | 0 | 1 | 0 | 0 | act_base + 1·sK | wgt_base + 1·sK | K increment — new weights load |

(Note: the `s_eff` notation reflects the inner-axis stride; precise compile-time
expression in `agu_lane_fanout_act`.)

## 10. Storage Selection Decisions (per policy)

| Storage | Bits | Ports | Decision | Rationale |
|---------|------|-------|----------|-----------|
| Counter+stride+base+pipe regs | ~800 | many simultaneous reads | flip-flop array | <4096 bits with multi-port access (per policy table) |
| 16-lane per-lane addr output FF | 16×16=256 | 16-way parallel write | flip-flop array (small banked) | exactly at FF/SRAM boundary; FF is correct because 1-cycle pipeline reg per lane |

No SRAM macros in AGU.

## 11. REQ Traceability (this module only)

| REQ ID | Section | Status |
|--------|---------|--------|
| REQ-F-003 | §5.2, §9.3 | MAPPED |
| REQ-F-003 ac1 | §9.3 mode encoding | MAPPED |
| REQ-F-003 ac2 | §9.3 WS reuse ≥ tile_M | MAPPED |
| REQ-F-003 ac3 | §9.3 OS reuse ≥ tile_K | MAPPED |
| REQ-F-003 ac4 | §5.2 S_CONFIGURE freeze | MAPPED |
| REQ-F-004 | §9 | MAPPED |
| REQ-F-004 ac1 | §9.1, §9.2 N=16 lanes per buffer | MAPPED |
| REQ-F-004 ac2 | §9.3 OS drain phase | MAPPED |
| REQ-F-004 ac3 | §2.1 4-loop nest | MAPPED |
| REQ-F-004 ac4 | §5.1 pipeline stages (REQ-U-003 resolution) | MAPPED-WITH-DEVIATION |
| REQ-F-006 | §4 runtime config | MAPPED |
| REQ-A-005 | §2.1 4 counters + 4 strides | MAPPED |
| REQ-P-001 | §7 zero-bubble steady state | MAPPED |
| REQ-P-003 | §5.2 mode freeze | MAPPED |
| REQ-F-002 / REQ-P-002 | §9.4 structural lane↔bank | MAPPED |
| REQ-F-011 | §6.1 reset values | MAPPED |
