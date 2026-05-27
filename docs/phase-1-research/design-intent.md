# Phase 1 Design Intent — Memory Subsystem Data Tiling Engine

- Date: 2026-05-07
- Source: User-provided inline specification (no specs/ documents)
- Status: Initial capture; pending user clarification on assumed parameters

## 1. Goal (User Statement, verbatim)

> 목표: 온칩 메모리(SRAM)에서 Systolic Array로 데이터를 효율적으로 공급하는 Tiling Engine 설계.

**Translation**: Design a Tiling Engine that efficiently feeds data from on-chip
SRAM into a Systolic Array.

## 2. Core Challenges (User Statement)

1. **Double Buffering** — overlap compute with data transfer to maximize Systolic
   Array utilization (PE busy ratio).
2. **Bank Conflict Resolution** — prevent collisions when multiple PEs access
   on-chip SRAM concurrently.
3. **Data Reuse** — Address Generation Unit (AGU) supporting Weight-Stationary
   and/or Output-Stationary dataflow.

## 3. Implicit Scope (derived from user statement)

- **Domain**: AI accelerator memory subsystem (GEMM/Conv2D feed engine)
- **Block Type**: SRAM ↔ Systolic Array DMA / Tiling Controller
- **NOT in scope (unless user confirms otherwise)**:
  - The Systolic Array PE itself
  - Off-chip memory controller (HBM/LPDDR PHY)
  - Top-level NoC / coherent fabric
- **IN scope**:
  - On-chip SRAM bank organization (or SRAM interface contract)
  - Double-buffered tile staging (Activation / Weight / Output buffers)
  - Address Generation Unit (AGU) with dataflow-aware tiling
  - Bank arbitration / conflict-avoidance scheduler
  - Handshake interface to PE array (left edge: activations, top edge: weights, right/bottom edge: outputs)

## 4. Assumed Parameters (FLAGGED — user MUST confirm)

| ID | Parameter | Assumed Default | Rationale | Confirm? |
|----|-----------|-----------------|-----------|----------|
| A-1 | Systolic Array shape | 16x16 PEs | Common entry-tier accelerator (TPU v1 = 256x256, Edge TPU = 64x64) | NEEDED |
| A-2 | Datatype | INT8 activation, INT8 weight, INT32 accumulator | Industry baseline for inference-class SA | NEEDED |
| A-3 | Dataflow style | Weight-Stationary (priority) + Output-Stationary (secondary) | User explicitly listed both | NEEDED |
| A-4 | Target frequency | 1.0 GHz | ASIC inference-class baseline | NEEDED |
| A-5 | Process node | 28nm or 7nm? | Affects SRAM compiler & timing | NEEDED |
| A-6 | Target throughput | 100% PE utilization at steady-state (256 MACs/cycle for 16x16) | Implied by "가동률 극대화" | NEEDED |
| A-7 | SRAM total size (per buffer) | 64 KiB activation, 64 KiB weight, 64 KiB output | Single-tile capacity for INT8 GEMM | NEEDED |
| A-8 | SRAM bank count | 16 banks (1 per PE row/col) | Match SA edge port count | NEEDED |
| A-9 | SRAM port type | Single-port (1R or 1W per cycle, banked) | Area-efficient default | NEEDED |
| A-10 | External DMA interface | AXI4 (DMA fills SRAM from DRAM) | Industry standard | NEEDED |
| A-11 | Trade-off priority | Throughput > Area > Power | Implied by "Utilization 극대화" | NEEDED |
| A-12 | Encoder/Decoder/Both | N/A — not a codec; AI accelerator memory | — | OK |
| A-13 | Verification strategy | cocotb + reference C model | Project default | NEEDED |
| A-14 | FPGA or ASIC | ASIC (per `rat_config.json` synthesis flow) | Detected from project config | NEEDED |

## 5. Trade-off Priority (assumed, pending confirmation)

1. **Throughput** (PE utilization ≥ 95% at steady-state) — PRIMARY
2. **Area** (SRAM dominates) — SECONDARY
3. **Power** (clock gating during PE-bubble) — TERTIARY
4. **Latency** (first-tile fill latency, masked by double buffering) — minor

## 6. Verification Strategy (assumed)

- Tier 1 (smoke): single-tile DMA → PE feed
- Tier 2 (unit): AGU address sequence equivalence vs C model
- Tier 3 (regression): full GEMM workload, multi-seed
- Reference model: C-based tile scheduler (DPI-C compatible)

## 7. Open Issues for User Approval

This document is a working draft. Before iron-requirements.json finalization,
user must confirm parameters A-1 through A-14 (or override).
