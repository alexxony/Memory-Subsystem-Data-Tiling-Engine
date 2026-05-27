# Domain Analysis — Memory Subsystem Data Tiling Engine

- Date: 2026-05-07
- Phase: 1 (Research)
- Selected Approach: L10 (Edge-Distributed + Ping-Pong + WS+OS + Skew FIFO)

## 1. Block Decomposition

```d2
direction: down

ext_host: External Host / DRAM {shape: rectangle}

dma: AXI4 DMA Engine (optional, OPEN-1-006) {shape: rectangle}
cfg: APB Config Register File {shape: rectangle}
fsm: Tile Lifecycle FSM {shape: rectangle}
agu: AGU (WS/OS Configurable Affine) {shape: rectangle}

sram_a: SRAM Bank Group A (Activation, N row-banks ping-pong) {shape: cylinder}
sram_w: SRAM Bank Group W (Weight, N col-banks ping-pong) {shape: cylinder}
sram_o: SRAM Bank Group O (Output, N col-banks ping-pong) {shape: cylinder}

skew_a: Skew FIFO A (per-row, depth 0..N-1) {shape: queue}
skew_w: Skew FIFO W (per-col, depth 0..N-1) {shape: queue}

sa: External Systolic Array (NxN, NOT in this design's scope) {shape: rectangle; style.stroke-dash: 3}

ext_host -> cfg: APB write tile descriptor
ext_host -> dma: trigger DMA
cfg -> fsm: configuration
fsm -> agu: tile_start
fsm -> dma: fill_request
dma -> sram_a: tile fill
dma -> sram_w: tile fill
agu -> sram_a: read addr
agu -> sram_w: read addr
agu -> sram_o: write addr
sram_a -> skew_a: act data
sram_w -> skew_w: wgt data
skew_a -> sa: diag-injected act
skew_w -> sa: diag-injected wgt
sa -> sram_o: result
sa -> fsm: out_valid
sram_o -> dma: drain (optional)
dma -> ext_host: write result
```

## 2. Cross-Block Dependency Matrix

| Producer → Consumer | Data | Rate | Synchronization |
|---------------------|------|------|-----------------|
| Host → CfgReg | Tile descriptors | sporadic | APB protocol |
| CfgReg → FSM | Mode bits, sizes | once-per-tile | Combinational fan-out |
| FSM → AGU | tile_start, mode, bounds | once-per-tile | 1-cycle handshake |
| FSM → DMA | fill request | once-per-tile (next-buffer) | 1-cycle handshake |
| AGU → SRAM_A | N read addrs | N addrs/cycle | Synchronous |
| AGU → SRAM_W | N read addrs | N addrs/cycle | Synchronous |
| AGU → SRAM_O | N write addrs | N addrs/cycle (drain) | Synchronous |
| SRAM_A → Skew_A | N data words (1-cycle later) | N data/cycle | Pipelined |
| SRAM_W → Skew_W | N data words (1-cycle later) | N data/cycle | Pipelined |
| Skew_A → SA | Diag-aligned act vector | N elements/cycle | Valid/Ready |
| Skew_W → SA | Diag-aligned wgt vector | N elements/cycle | Valid/Ready |
| SA → SRAM_O | Result vector | N partial sums/cycle | Valid/Ready |
| DMA → SRAM_A/W | Tile fill | up to 64 bits/cycle (AXI) | AXI4 protocol |
| DMA → Host | Output drain | up to 64 bits/cycle | AXI4 protocol |
| SRAM_O → FSM | drain_done | once-per-tile | Counter |

## 3. Per-Block Timing Targets (Phase 1 estimates)

| Block | Frequency | Throughput | Latency |
|-------|-----------|------------|---------|
| AGU | 1.0 GHz | 3N addrs/cycle | 1 cycle |
| SRAM Bank | 1.0 GHz | 1 R or W/cycle | 1 cycle read, 0 cycle write |
| Skew FIFO | 1.0 GHz | 1 elem/cycle/edge | row_idx cycles |
| Tile FSM | 1.0 GHz | 1 transition/tile | 2 cycles |
| APB Reg File | 1.0 GHz | 1 trans/2 cycles | 2 cycles |
| AXI DMA | 1.0 GHz | 1 beat/cycle | 4-8 cycles fill→done |

## 4. Steady-State Data Flow Analysis

```mermaid
flowchart LR
  subgraph Tile_i_compute
    A[AGU emit addr] --> B[SRAM read]
    B --> C[Skew FIFO]
    C --> D[SA compute]
    D --> E[SRAM_O write]
  end
  subgraph Tile_i+1_fill
    F[DMA AXI read] --> G[SRAM A/W write to alt buffer]
  end
  Tile_i_compute -. parallel .- Tile_i+1_fill
```

Key insight: Tile_i compute (E above) and Tile_i+1 fill (G above) target DIFFERENT
physical SRAM regions (ping-pong) → no port contention → 100% utilization possible.

## 5. Fixed-Point / Datatype Constraints

| Signal | Width | Format | Notes |
|--------|-------|--------|-------|
| Activation | 8 bits | INT8 (signed) | OPEN-1-008 |
| Weight | 8 bits | INT8 (signed) | OPEN-1-008 |
| MAC product | 16 bits | INT16 (signed) | Internal to PE (out of scope) |
| Accumulator (output) | 32 bits | INT32 (signed) | Stored in SRAM_O |
| Address | 16 bits | unsigned | Per-bank addressable |
| AXI data | 64 bits | packed bytes | DMA |

## 6. Cross-Block Issues Identified

### Issue 1: Skew FIFO drain on tile boundary
- Question: when ping-pong toggle happens, does the skew FIFO carry data from tile_i
  into tile_i+1?
- Resolution: Skew FIFO MUST be flushed at tile boundary. FSM asserts skew_drain
  before tile_done; alternatively, skew depth always matches tile length so it drains
  naturally.

### Issue 2: DMA write to SRAM bank vs PE read of same bank
- Question: AXI DMA fills buffer A while AGU reads buffer B — what if address ranges overlap?
- Resolution: Buffer A and B occupy disjoint address halves of each bank (ping-pong via
  upper address bit), guaranteeing no port contention even on shared single-port SRAM.

### Issue 3: AXI clock domain crossing
- Question: AXI4 DMA may run on a different clock than sys_clk.
- Resolution: Phase 3 adds CDC synchronizers if domains differ. Default: assume single
  domain (sys_clk == aclk) for Phase 1; flag for Phase 3 review.

### Issue 4: Backpressure propagation depth
- Question: SA backpressure → skew FIFO → SRAM read pipeline. Depth?
- Resolution: 2-stage pipeline (SRAM read + skew push) requires backpressure to handle
  in-flight reads. Skew FIFO provides 1+ entries of slack. Phase 2 confirms FIFO depth.

### Issue 5: Output bank conflicts during simultaneous SA write + DMA drain
- Question: SA writes results into SRAM_O while DMA drains previous tile's results.
- Resolution: SRAM_O also ping-pong; SA writes one half, DMA drains other half.

## 7. Pipeline Hazards

- **RAW (Read-After-Write)** within same tile: prevented because AGU emits write
  addresses only in drain phase (after compute completes for the tile).
- **WAW**: prevented by ping-pong (writes target alternate buffer halves).
- **Structural**: prevented by edge-distributed banking (1 PE row ↔ 1 row-bank).

## 8. Verification Hooks

| Assertion | Coverage Goal |
|-----------|---------------|
| `assert(no two AGU read addrs target same bank in same cycle)` | 100% |
| `assert(skew FIFO never overflows)` | 100% |
| `assert(tile_done implies all PE pipeline drained)` | 100% |
| Cover: WS mode + tile size variations | 100% |
| Cover: OS mode + tile size variations | 100% |
| Cover: Mode switch between consecutive tiles | 100% |
| Cover: DMA-stall scenarios | 100% |

## 9. Phase 2 Handoff Items

Phase 2 architecture must:
1. Resolve OPEN-1-001 (final candidate selection) with user.
2. Size SRAM banks (OPEN-1-003) per workload analysis.
3. Decide N (OPEN-1-002) — fixed or parameterizable.
4. Confirm DMA inclusion (OPEN-1-006) and detailed AXI parameters.
5. Verify skew FIFO depth scaling with N.
6. Build C reference model implementing AGU + WS/OS dataflow + skew injection.
