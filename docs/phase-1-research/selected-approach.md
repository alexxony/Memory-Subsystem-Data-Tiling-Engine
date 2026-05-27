# Selected Approach — Phase 1 Research

- Date: 2026-05-07
- Status: PROPOSED (pending user confirmation; default = L10)

## 1. Selected Candidate

**L10 — Edge-Distributed SRAM + Ping-Pong Double Buffer + WS+OS Configurable AGU + Skewed Injection FIFO**

Reasoning: Best spec-fit (covers user's 3 challenges directly), lowest risk among
full-coverage candidates, structural bank-conflict avoidance, decoupled from PE
microarch via skew FIFO.

## 2. Performance Targets (proposed defaults)

| Metric | Target | Source |
|--------|--------|--------|
| PE utilization at steady-state | ≥ 95% | User's "가동률 극대화" |
| Pipeline fill latency | ≤ (2·N + skew_depth) cycles for NxN SA | Inherent to systolic geometry |
| Tile transition gap | 0 cycles (overlapped via ping-pong) | Double-buffer requirement |
| Bank conflict rate | 0 conflicts (structural) | User's "충돌 방지 로직" |
| Clock frequency | 1.0 GHz (ASIC) | Industry baseline |
| SA dimension | 16×16 (assumed; configurable parameter) | Mid-tier accelerator default |
| Datatype | INT8 act / INT8 wgt / INT32 acc | Inference baseline |

## 3. Key Algorithm Parameters

### 3.1 Banking Strategy

- **N row-banks** of activation SRAM (1 bank per SA row)
- **N col-banks** of weight SRAM (1 bank per SA column)
- **N col-banks** of output SRAM (1 bank per SA column, INT32)
- Each bank: single-port (1R or 1W per cycle)
- Bank width = datatype width (8 bits)

### 3.2 Double Buffering

- Per-bank ping-pong (2 physical SRAM macros per logical buffer, OR depth-doubled with
  upper/lower address halves serving as A/B)
- Compute consumes from buffer X while DMA fills buffer Y
- Toggle on tile boundary

### 3.3 Address Generation Unit

- Counter-cascade affine generator: `addr = base + Σᵢ idxᵢ · strideᵢ`
- Mode bit: WS or OS (selects loop ordering)
  - WS: weight loaded once, reused across activation tile (loop order: K-outer, M/N-inner)
  - OS: output accumulated in PE, A/W streamed (loop order: M/N-outer, K-inner)
- ≥ 4 nested loop counters (M, N, K, batch)
- Programmable via configuration register

### 3.4 Skewed Injection FIFO

- Per-row FIFO of depth (row_idx) at activation injection edge
- Per-column FIFO of depth (col_idx) at weight injection edge
- Provides diagonal data injection geometry
- Drained by SA at 1 element/cycle/edge

### 3.5 Bank Conflict Avoidance

- Structural: each PE row reads from its dedicated row-bank, each PE column reads
  from its dedicated col-bank → zero contention at SRAM ports
- AGU per-bank emits 1 address per cycle in lockstep
- No arbitration logic required in steady-state path

## 4. Eliminated Candidates and Rejection Reasons

| ID | Reason for Rejection |
|----|----------------------|
| L1, L2 | Partial spec-fit (single dataflow only) — user requires both WS and OS |
| L4 | Over-engineered (300+ kGE polyhedral AGU); unnecessary flexibility |
| L5 | Row-Stationary not in user's stated dataflow list; would need re-spec |
| L6 | XOR-banking pattern-specific, less general than edge-distributed |
| L7 | im2col on-the-fly is Conv2D extension; out of stated scope (open item) |
| L8 | 4-buffer rolling scheme more complex; 2-buffer sufficient if SRAM fill ≤ compute time |
| L9 | Centralized arbiter loses 5-15% throughput on conflict; violates "극대화" intent |
| L11 | NVDLA-style is industrial-strength over-engineering |
| L12 | Kept as alternative if DMA scope is confirmed (becomes L10+DMA = ≈L12) |

## 5. Open Decisions Deferred to Phase 2

See `open-requirements.json`. Headline items:

- OPEN-1-002: SA dimension (parameter N)
- OPEN-1-003: SRAM bank depth and width
- OPEN-1-004: Skew FIFO depth allocation strategy
- OPEN-1-005: AGU loop nest depth
- OPEN-1-006: External DMA inclusion (S2 scope)
- OPEN-1-007: Conv2D im2col support (S3 scope)

## 6. Architecture Sketch

```d2
# Tiling Engine top-level (selected L10 candidate)
direction: right

ext_dma: External DMA / Host {
  shape: rectangle
}

sram_bank_a: Activation SRAM Banks (N row-banks, ping-pong) {
  shape: cylinder
}
sram_bank_w: Weight SRAM Banks (N col-banks, ping-pong) {
  shape: cylinder
}
sram_bank_o: Output SRAM Banks (N col-banks, ping-pong) {
  shape: cylinder
}

agu: AGU (WS/OS configurable affine) {
  shape: rectangle
}

skew_a: Activation Skew FIFOs (depth 0..N-1) {
  shape: queue
}
skew_w: Weight Skew FIFOs (depth 0..N-1) {
  shape: queue
}

sa: Systolic Array (NxN PE) {
  shape: rectangle
}

ext_dma -> sram_bank_a: tile fill
ext_dma -> sram_bank_w: tile fill
agu -> sram_bank_a: read addr
agu -> sram_bank_w: read addr
agu -> sram_bank_o: write addr
sram_bank_a -> skew_a: act
sram_bank_w -> skew_w: wgt
skew_a -> sa: diag-injected act
skew_w -> sa: diag-injected wgt
sa -> sram_bank_o: result
```

## 7. Pipeline Stages (proposed)

```mermaid
flowchart LR
  S0[Tile Schedule] --> S1[AGU: Generate Addresses]
  S1 --> S2[SRAM Read]
  S2 --> S3[Skew FIFO]
  S3 --> S4[SA Compute]
  S4 --> S5[SRAM Write Output]
  S5 --> S6[Tile Done / Toggle Buffer]
```

Compute stage S2-S5 fully overlapped with next-tile fill on alternate buffer.
