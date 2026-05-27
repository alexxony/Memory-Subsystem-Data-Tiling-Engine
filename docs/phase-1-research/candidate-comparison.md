# Candidate Comparison Matrix — Phase 1 Research

- Date: 2026-05-07
- Source: solution-tree.json (12 leaf candidates)
- Scoring axes: Throughput, Memory BW, Gate Cost, Power, Risk, Flexibility, Spec-Fit

## 1. Comparison Matrix (12 leaves)

| ID  | Name                                   | Throughput | Mem BW/PE | Gate (kGE) | Power | Risk | Flex | Spec-Fit | Score |
|-----|----------------------------------------|------------|-----------|------------|-------|------|------|----------|-------|
| L1  | Edge-Dist + Ping-Pong + WS Affine     | 100%       | 1.0 r/c   | 60         | LOW   | LOW  | LOW  | PARTIAL  | 7.8   |
| L2  | Edge-Dist + Ping-Pong + OS Affine     | 100%       | 2.0 r/c   | 75         | MED   | LOW  | LOW  | PARTIAL  | 7.5   |
| L3  | Edge-Dist + Ping-Pong + WS+OS Config  | 100%       | 1-2 r/c   | 95         | MED   | MED  | MED  | FULL     | **9.1** |
| L4  | Centralized + Triple-Buf + Polyhedral | 95%        | Variable  | 300        | HIGH  | HIGH | HIGH | OVER     | 5.2   |
| L5  | Hierarch L0+L1 (Eyeriss RS)           | 100%       | 0.5 r/c   | 200        | LOW   | MED  | LOW  | MISMATCH | 6.4   |
| L6  | XOR-Banked + WS Affine                | 100%       | 1.0 r/c   | 85         | MED   | MED  | LOW  | PARTIAL  | 7.4   |
| L7  | Edge-Dist + WS+OS + im2col on-fly     | 95-100%    | 1-2 r/c   | 150        | MED   | M-H  | M-H  | EXTENDED | 7.0   |
| L8  | Edge-Dist + N-buffer + WS+OS          | 100%       | 1-2 r/c   | 130        | M-H   | MED  | MED  | FULL     | **8.7** |
| L9  | Centralized + Conflict-Detect + WS    | 85-95%     | 1.0 r/c   | 120        | MED   | MED  | LOW  | PARTIAL  | 6.8   |
| L10 | Edge-Dist + WS+OS + Skewed FIFO       | 100%       | 1-2 r/c   | 110        | MED   | LOW  | MED  | FULL+    | **9.2** |
| L11 | NVDLA-style CBUF + Sequencer          | 95%        | Variable  | 400+       | MED   | HIGH | HIGH | OVER     | 5.0   |
| L12 | Gemmini-style Scratchpad + DMA        | 100%       | 1-2 r/c   | 180        | MED   | LOW  | MED  | FULL+    | **8.9** |

**Score formula**: weighted(Throughput 0.30, Spec-Fit 0.25, Risk 0.15, Gate 0.15, Power 0.10, Flex 0.05)
where each axis is normalized 0-10 and Risk/Gate/Power are inverted (lower is better).

## 2. Pareto-Optimal Set

| Pareto Frontier | ID | Name | Why Pareto |
|-----------------|----|----|------------|
| 1 | **L1** | Edge-Dist + WS-only | Lowest gate, simplest |
| 2 | **L3** | Edge-Dist + WS+OS Configurable | Best spec-fit at moderate cost |
| 3 | **L10** | Edge-Dist + WS+OS + Skew FIFO | Best spec-fit + addresses SA-edge skew explicitly |
| 4 | **L12** | Gemmini-style + DMA | Highest reference-design credibility, includes DMA |
| 5 | **L8** | Edge-Dist + N-buffer | Best DRAM latency tolerance |

L4, L5, L11 are dominated (over-scoped) or mismatch (RS dataflow not requested).

## 3. Top-3 Recommendation for User Selection

### Option A — L10: Edge-Distributed + Ping-Pong + WS+OS + Skewed Injection FIFOs

- **Best for**: User's exact stated requirements (WS+OS, double buffer, bank-conflict-free).
- **Architecture**: Per-row activation SRAM, per-column weight SRAM (TPU-v1-style banking).
  Skew FIFOs at SA edges to inject diagonal-aligned data without bank conflicts.
- **AGU**: Counter-cascade affine generator with WS/OS mode bit.
- **Pros**: 100% PE utilization at steady-state, no bank conflicts by construction (banking
  matches PE layout), low risk, ~110 kGE excluding SRAM.
- **Cons**: Limited to GEMM-friendly access patterns (no on-the-fly Conv2D im2col).
- **Reference**: TPU v1 (Jouppi et al. ISCA'17) — but with explicit skew injection

### Option B — L3: Edge-Distributed + Ping-Pong + WS+OS Configurable AGU

- **Best for**: Lowest-area solution that still covers WS+OS dataflow.
- **Architecture**: Same banking as L10 but without explicit skew FIFOs (relies on
  PE-internal pipeline registers for skew).
- **AGU**: Configurable WS/OS affine.
- **Pros**: Smallest gate count among full-spec candidates (~95 kGE).
- **Cons**: Skew handling pushed to PE side — couples Tiling Engine to PE microarchitecture.
- **Reference**: Generic systolic textbook design (Kung 1982)

### Option C — L12: Gemmini-style Scratchpad + DMA + WS+OS AGU

- **Best for**: Realistic system context (includes DRAM↔SRAM DMA).
- **Architecture**: Banked scratchpad SRAM, multi-bank load/store DMA, configurable AGU,
  ROCC-style command interface.
- **Pros**: Most published reference design, robust DMA, well-validated WS+OS support.
- **Cons**: Larger scope (~180 kGE), introduces AXI4 DMA complexity, depends on host
  command interface design.
- **Reference**: Gemmini (Genc et al. DAC'21), Berkeley.

## 4. Trade-off Summary

| Axis              | A (L10) | B (L3) | C (L12) |
|-------------------|---------|--------|---------|
| Spec exact match  | ★★★    | ★★    | ★★    |
| Gate efficiency   | ★★    | ★★★   | ★      |
| DRAM↔SRAM included | ✗      | ✗     | ✓      |
| PE-coupling risk  | LOW    | MED   | LOW    |
| Risk overall      | LOW    | MED   | LOW    |
| Throughput        | 100%   | 100%  | 100%   |

## 5. RECOMMENDED Default Selection

**Option A (L10)** is recommended as the default:

1. Best Spec-Fit: covers all 3 user-stated challenges (double buffer, bank conflict, WS+OS reuse).
2. Lowest risk: skew FIFOs decouple Tiling Engine from PE microarchitecture.
3. Reasonable gate cost (~110 kGE excl. SRAM).
4. Bank conflict avoidance is structural (no arbitration latency).

If user later requires DRAM-side DMA, L10 can be extended → L10+DMA (≈ L12 capability).

## 6. Open Items Pushed to Phase 2

- OPEN-1-001: Final selection between A/B/C (user input expected)
- OPEN-1-002: SA dimension (16x16 default; impacts skew FIFO depth)
- OPEN-1-003: SRAM bank count and width (matches SA dimension)
- OPEN-1-004: Number of buffer copies (2 vs 3 vs 4)
- OPEN-1-005: AGU programmability depth (loop nest count)
- OPEN-1-006: External DMA interface inclusion (in/out of scope)
- OPEN-1-007: im2col on-the-fly support (Conv2D extension)
