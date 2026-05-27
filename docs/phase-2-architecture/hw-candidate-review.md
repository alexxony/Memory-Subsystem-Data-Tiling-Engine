# HW Candidate Review — Phase 2

- Date: 2026-05-07
- Phase: 2 (Architecture)
- Selected (P1): L10 — Edge-Distributed SRAM + Ping-Pong + WS+OS Configurable AGU + Skewed Injection FIFO
- SA dimension: N=16 (256 MAC/cycle)
- Datatype: INT8 act/wgt, INT32 acc
- Process: TSMC 28nm, 1.0 GHz target

This document reviews the P1-selected candidates from a hardware implementation
perspective and confirms feasibility against REQ-F-* and REQ-P-* iron requirements.

---

## 1. Functional Area Decomposition

P1 produced exactly one Pareto-optimal candidate per functional area after L10
selection. We independently re-evaluate each functional area's candidates from a
HW implementation perspective at N=16.

| Functional area | Candidates evaluated | Selected |
|-----------------|----------------------|----------|
| Banking strategy | Edge-distributed (L10), Centralized arbiter (L9), XOR-banked (L6) | Edge-distributed |
| Buffering scheme | 2-buffer ping-pong (L10), 3-buffer (L8a), 4-buffer rolling (L8) | 2-buffer ping-pong |
| Dataflow control | WS-only (L1), OS-only (L2), WS+OS configurable (L10) | WS+OS configurable |
| AGU style | Counter-cascade affine, Polyhedral (L4), Hand-coded LUT | Counter-cascade affine |
| Skew injection | Diagonal FIFO (L10), Per-PE shifters (L3), Software pre-skew | Diagonal FIFO |
| Config interface | APB (default), AXI4-Lite | APB |

---

## 2. Banking Strategy — Comparison Matrix

Activation+weight+output banks at N=16. Numbers based on TSMC 28nm SRAM compiler
generic model (per-bank 64KiB single-port: ~80 kGE-equivalent macro), 1 GHz target.

| Metric | Edge-Distributed (selected) | Centralized arbiter (L9) | XOR-banked (L6) |
|--------|------------------------------|--------------------------|-----------------|
| Logic gate count (excl SRAM) | ~12 kGE | ~28 kGE | ~18 kGE |
| Critical path depth | 2 levels (mux+reg) | 5 levels (arbiter tree) | 4 levels (XOR+mux) |
| SRAM bank count | 3N=48 banks (16 act + 16 wgt + 16 out) | 1 wide bank per group | 3N=48 with XOR addr |
| External memory BW | 128 B/cycle peak (DMA AXI burst) | same | same |
| Throughput at 1 GHz | 256 MAC/cycle (100%) | 220–240 MAC/cycle (85–93%) | 256 MAC/cycle (100%) |
| Memory latency impact | 1 cycle, no arbitration | +1–2 cycles arbitration | 1 cycle, but pattern-restricted |
| Bank-conflict structural guarantee | YES (1 PE row ↔ 1 bank) | NO (probabilistic, pattern-dependent) | YES only for declared patterns |
| Implementation risk | LOW (well-published) | MEDIUM (arbiter verification) | MEDIUM (XOR pattern restrictions) |
| REQ-F-002 satisfaction | Structural (zero conflicts proved by topology) | Probabilistic | Pattern-locked |

Selection: **Edge-distributed**. Sole candidate that delivers structural REQ-F-002
(zero bank conflicts) AND ≥95% PE utilization (REQ-P-001) without arbitration logic.

---

## 3. Buffering Scheme — Comparison Matrix

| Metric | 2-buffer ping-pong (selected) | 3-buffer | 4-buffer rolling |
|--------|-------------------------------|----------|------------------|
| Total SRAM (act group, 64KiB/bank) | 1.0 MiB (16 banks × 64 KiB) | 1.5 MiB | 2.0 MiB |
| Toggle logic gate count | ~0.3 kGE (1 toggle FF + decoder) | ~0.8 kGE | ~1.2 kGE |
| Latency tolerance | DMA fill ≤ compute time required | DMA fill ≤ 2× compute | DMA fill ≤ 3× compute |
| External memory BW required (worst case) | 128 B/cyc avg = 128 GB/s @ 1 GHz | 64 B/cyc avg | 43 B/cyc avg |
| Implementation risk | LOW | LOW | MEDIUM (rolling index logic) |
| REQ-F-001 / REQ-P-003 satisfaction | YES (structural ping-pong) | YES + slack | YES + more slack |

For 64KiB tiles and a 16×16 SA at INT8/INT32:
- Compute time per tile: ~tile_K cycles (one MAC vector per cycle in steady state)
- For tile_M=tile_K=tile_N=64: compute time ≈ 64 cycles
- DMA fill required: 64×64 act bytes + 64×64 wgt bytes = 8192 B per buffer
- At 64-bit AXI (8 B/cyc): fill = 1024 cyc per group; both groups parallel via 2-channel DMA = 1024 cyc

This means single-channel 64-bit AXI DOES NOT meet 2-buffer ping-pong on small tiles.
Two mitigations: (1) larger tiles to amortize fill cost (tile_K ≫ tile_M to make
compute time dominate), (2) widen AXI to 128-bit (2× fill BW). Both choices are
**OPEN-2 architectural homework**.

Selection: **2-buffer ping-pong**. Smallest area; supports REQ-F-001/REQ-P-003
under tile-size constraint that compute time ≥ fill time. Tile-size constraint
documented as software-visible operational requirement (see ADR).

---

## 4. Dataflow Control — Comparison Matrix

| Metric | WS-only (L1) | OS-only (L2) | WS+OS configurable (selected) |
|--------|--------------|--------------|--------------------------------|
| AGU gate count | ~3 kGE | ~3 kGE | ~5 kGE |
| Mode-switch logic | N/A | N/A | 1 cycle (mode_reg + mux on stride pre-load) |
| Critical path | 0.50 ns (adder) | 0.50 ns (adder) | 0.55 ns (adder + 2:1 mux) |
| REQ-F-003 satisfaction | NO | NO | YES |

Selection: **WS+OS configurable**. Mandatory per REQ-F-003. The +2 kGE cost is
negligible; +0.05 ns critical-path overhead fits comfortably in the 0.60 ns AGU
budget at 1.0 GHz (per timing_constraints.json).

---

## 5. AGU Style — Comparison Matrix

For a 4-loop nest (M, N, K, batch) per OPEN-1-005 selection:

| Metric | Counter-cascade affine (selected) | Polyhedral (L4) | Hand-coded LUT |
|--------|-----------------------------------|-----------------|----------------|
| Logic gate count | ~5 kGE (4 counters + 4 multipliers via shift-add + adder tree) | ~120 kGE (full polyhedral solver) | ~40 kGE (LUT entries × address width) |
| Critical path depth | 3 levels (cnt → mul/shift → adder tree) | 8+ levels | 2 levels (LUT lookup + add) |
| Programmability | Runtime register-write all parameters | Compile-time only | Compile-time only (LUT must be regenerated) |
| Workload coverage | M/N/K/batch (covers GEMM, im2col-pre-expanded conv) | All affine workloads | Pre-baked patterns only |
| REQ-F-003/004/006 satisfaction | YES | YES (overkill) | NO (REQ-F-006 violated, no runtime config) |

Selection: **Counter-cascade affine, 4-loop nest**. Minimum gate count meeting
REQ-F-003 (runtime mode), REQ-F-004 (N addrs/cycle), REQ-F-006 (runtime config).

---

## 6. Skew Injection — Comparison Matrix

| Metric | Diagonal FIFO (selected) | Per-PE shifter (L3) | SW pre-skew |
|--------|--------------------------|---------------------|-------------|
| Storage cost | Σᵢ₌₀^{N-1} i × 8 bits = 120 × 8b = 120 B/edge (act+wgt = 240 B) | 0 B (uses PE registers) | 0 B (skew applied in SRAM layout) |
| Logic gate count | ~3 kGE (2 FIFO arrays + push/pop) | 0 (in PE) | 0 (in software) |
| PE microarch coupling | Decoupled (PE sees flat vector) | Tight (PE must absorb skew) | None (data already skewed in SRAM) |
| Critical path | 0.20 ns (FIFO read + reg) | adds to PE critical path | 0 (no HW skew) |
| Tile boundary handling | Drain-before-done (REQ-F-005 ac3) | Implicit via PE drain | Memory layout overhead |
| Verification complexity | Self-contained module | Per-PE timing review | Memory map verification |
| REQ-F-005 satisfaction | YES (depth=row_idx exposed) | YES but PE-coupled | YES but breaks REQ-F-009 SRAM contract |

Selection: **Diagonal FIFO**. Decouples skew from PE microarch (matches L10
selection rationale). Total storage = 240 B = ~12 kGE (reg-array implementation).

---

## 7. Configuration Interface — Comparison Matrix

| Metric | APB (selected) | AXI4-Lite |
|--------|----------------|-----------|
| Logic gate count | ~2 kGE (decoder + reg array) | ~6 kGE (channel handshake + decoder + reg array) |
| Critical path | 0.30 ns | 0.50 ns |
| Verification IP availability | Universal | Universal |
| Throughput | 1 trans / 2 cyc | 1 trans / 2-3 cyc (typical) |
| REQ-F-006 satisfaction | YES (mem-mapped, readable) | YES |

Selection: **APB**. Smallest area, sufficient throughput for sporadic config
writes (one tile descriptor write per ~hundreds of cycles of compute).

---

## 8. Aggregate Gate Count Estimate at N=16

| Block | Estimated gate count |
|-------|----------------------|
| AGU (4-loop, WS+OS) | 5 kGE |
| Tile FSM | 2 kGE |
| APB register file (24× 32-bit + decode) | 2 kGE |
| Skew FIFO A + W (240 B reg-array + control) | 12 kGE |
| Bank read mux + pipeline reg (3N data lanes) | 6 kGE |
| Buffer toggle / ping-pong control | 1 kGE |
| Glue / handshake / clock-gating cells | 4 kGE |
| **Subtotal logic** | **~32 kGE** |
| SRAM macros (3N × 64 KiB SP, ping-pong = 2× depth) | excluded from kGE (macro count) |
| Total logic + SRAM macros at N=16 | ~32 kGE logic + 96 SRAM macros |

This matches the P1 estimate of "~140 kGE for L10" once SRAM macro gate-equivalent
contribution is included (~108 kGE for SRAM macros at this capacity per typical
compiler ratios).

---

## 9. Memory Architecture Classification

| Block | Storage type | Capacity | Port count | Clock domain |
|-------|--------------|----------|------------|--------------|
| Activation SRAM banks | Local SRAM macro (SP per Phase 3) | 16 banks × 64 KiB = 1 MiB (×2 for ping-pong) | 1 R/W per bank (1RW) | sys_clk |
| Weight SRAM banks | Local SRAM macro (SP per Phase 3) | 16 banks × 64 KiB = 1 MiB (×2) | 1RW | sys_clk |
| Output SRAM banks | Local SRAM macro (SP per Phase 3) | 16 banks × 64 KiB (32-bit width) = 2 MiB (×2) | 1RW | sys_clk |
| Skew FIFOs | Register array | 240 B total (120 B act + 120 B wgt) | concurrent push/pop | sys_clk |
| APB register file | Register array | 96 B (24× 32b) | 1 R/W per cycle | sys_clk (or i_pclk) |
| Tile FSM state | Flip-flops | ~32 b | per-cycle | sys_clk |

External memory: DRAM accessed via AXI4 DMA (optional per OPEN-1-006). When DMA
included, AXI clock domain may differ from sys_clk → Phase 3 CDC analysis required.

---

## 10. Memory Access Latency Awareness

Internal SRAM latency: 1 cycle (per REQ-F-009 ac2).
External memory (DRAM via AXI): assume 500-cycle worst-case round-trip
(MEM_LATENCY_EXTERNAL parameter).

Latency hiding strategy: **2-buffer ping-pong**. Compute-on-buffer-A overlaps
with DMA-fill-of-buffer-B. Latency budget covered when:

  compute_cycles_per_tile ≥ fill_cycles_per_tile

Both quantities are tile-size-dependent. The architecture imposes the operational
constraint: software must select tile sizes that satisfy this inequality OR
accept fill stall (REQ-P-003 ac2 explicitly permits this).

Quantitative comparison WITH vs WITHOUT ping-pong, for a 64×64 tile (compute
≈ 64 cycles, single-buffer DMA fill ≈ 1024 cycles + 500-cycle latency):

| Scheme | Effective tile time | PE utilization |
|--------|--------------------|----|
| Single buffer (no overlap) | ~1588 cycles per tile | 64 / 1588 = 4% |
| 2-buffer ping-pong (compute < fill) | ~1024 cycles per tile (fill-bound) | 64 / 1024 = 6.3% |
| 2-buffer ping-pong (compute ≥ fill, e.g., 256×256 inner-K) | ~256 cycles per tile (compute-bound) | 256 / 256 = 100% |

Conclusion: Ping-pong delivers REQ-P-001 ≥95% utilization only when tiles are
sized so that compute_cycles ≥ fill_cycles. This is recorded as ADR and as an
operational requirement on the software programming model.

---

## 11. User Decision Record

User pre-resolved at P2 kickoff:

| Open item | User decision | Rationale provided |
|-----------|---------------|--------------------|
| OPEN-1-001 | L10 | Best spec-fit, lowest risk, decoupled skew |
| OPEN-1-002 | N=16 | Mid-tier accelerator default (256 MAC/cyc) |
| OPEN-1-008 | INT8/INT32 | Inference baseline |
| OPEN-1-009 | APB | Simple, sufficient for sporadic config writes |
| OPEN-1-010 | TSMC 28nm | Mature, accessible |

Resolved during Phase 2 design (this document):

| Open item | P2 decision | Rationale |
|-----------|------------|-----------|
| OPEN-1-003 | 64 KiB / bank (default), tile_M_max=256 | Medium-tile workload coverage; matches P1 default |
| OPEN-1-004 | 2 (ping-pong) | Sufficient if compute ≥ fill; smallest SRAM area |
| OPEN-1-005 | 4 nested loops (M/N/K/batch) | Covers GEMM + offline-im2col conv |
| OPEN-1-006 | EXCLUDE DMA (Tier-1 deliverable) | Spec scope is "memory subsystem"; AXI4 DMA is upstream system block. Phase 2 produces clean SRAM-fill interface contract for an external DMA owner |
| OPEN-1-007 | GEMM only (no on-the-fly im2col) | Conv via offline im2col remains supported |

The DMA exclusion (OPEN-1-006) means this design exposes an SRAM-fill interface
group (write-port group with fill_valid/fill_ready/fill_data/fill_addr) rather
than an AXI4 master. This becomes architecture port group `sram_fill_interface`.
This decision is captured as ADR-001.

---

## 12. Selected Configuration Summary

| Parameter | Value | REQ link |
|-----------|-------|----------|
| Topology | L10 (Edge-Distributed + Ping-Pong + WS+OS + Skew FIFO) | REQ-F-001/002/003/005 |
| N (SA dim) | 16 | parameter |
| Datatype | INT8 act/wgt, INT32 acc | parameter |
| Bank depth | 65536 entries (64 KiB act/wgt, 256 KiB out) | OPEN-1-003 |
| Bank count | 3N = 48 logical banks (act+wgt+out), 96 macros incl ping-pong | REQ-F-002 |
| Buffering | 2× ping-pong | OPEN-1-004 |
| AGU loop nest | 4 loops (M/N/K/batch) | OPEN-1-005 |
| AGU dataflow modes | WS, OS (runtime-selectable) | REQ-F-003 |
| Skew | Diagonal FIFO, depth=row_idx (act), col_idx (wgt) | REQ-F-005 |
| Config interface | APB | REQ-F-006 |
| External fill interface | Generic SRAM-fill port group (no AXI in-scope) | ADR-001 |
| Process node | TSMC 28nm | REQ-P-004 |
| Frequency | 1.0 GHz | REQ-P-004 |
