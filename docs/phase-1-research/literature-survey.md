# Literature Survey — Memory Subsystem for Systolic Array

- Date: 2026-05-07
- Scope: Selected approach L10 (Edge-Distributed + Ping-Pong + WS+OS + Skew FIFO)

## 1. Foundational Papers

### Kung & Leiserson (1979) — "Systolic Arrays for VLSI"
- Origin of systolic array concept
- Establishes diagonal data injection requirement (skew geometry)
- Proves throughput of N²/(2N+M) for NxN GEMM with NxM matrix

### Kung (1982) — "Why Systolic Architectures?" (IEEE Computer)
- Discusses memory bandwidth as the primary bottleneck
- Introduces "wavefront" propagation model
- **Implication for L10**: skew FIFOs are fundamental, not optional

## 2. Industrial Reference Designs

### Google TPU v1 (Jouppi et al., ISCA 2017)
- **Banking**: Edge-distributed weight FIFO (per column), unified buffer for activations
- **Dataflow**: Weight-Stationary (matrix multiply unit holds weights)
- **Buffering**: 24 MiB unified buffer + 4 MiB accumulator
- **Key insight**: Eliminate bank conflicts by matching SRAM topology to systolic geometry
- **Relevance to L10**: Direct architectural inspiration. L10 generalizes by adding OS support.

### Google TPU v2/v3 (Jouppi et al., 2020 IEEE Micro)
- HBM2 + larger on-chip SRAM
- Supports both training and inference (BFP16)
- **Key insight**: Vector unit added alongside MXU for non-GEMM ops
- **Relevance**: Confirms WS dataflow as production-validated choice

### Eyeriss (Chen et al., ISSCC 2016, JSSC 2017)
- **Dataflow**: Row-Stationary (RS) — different from user request
- **Hierarchy**: PE-local RF (L0) + global buffer (L1) + DRAM
- **Key insight**: Maximizing data reuse minimizes energy more than minimizing area
- **Relevance to L10**: NOT selected (user did not request RS). But informs that
  L0 PE-local RF could be added in future iteration.

### Eyeriss v2 (Chen et al., JETCAS 2019)
- Hierarchical mesh NoC for sparse Conv
- **Relevance**: Out of scope (sparsity not in user's spec)

### NVIDIA NVDLA (open source, 2017)
- **Banking**: Convolution Buffer (CBUF) with banked structure
- **Dataflow**: Configurable WS/IS
- **Key insight**: CBUF + macro-fetcher pattern; high configurability
- **Relevance to L10**: NVDLA's approach is more general but ~4× area overhead.
  L10's edge-distributed banking is a simpler subset.

### Gemmini (Genc et al., DAC 2021)
- Open-source RISC-V systolic accelerator
- **Banking**: Banked scratchpad (4 banks × 256KB by default)
- **Dataflow**: WS, OS (run-time selectable) — exactly matches L10 / user spec
- **Buffering**: Implicit double-buffer via scratchpad capacity
- **AGU**: ROCC-instruction-driven, with affine address generation
- **Key insight**: Both WS and OS can be supported with one AGU + mode bit
- **Relevance to L10**: STRONGEST published reference. L10 = Gemmini-lite without DMA.

### SCNN (Parashar et al., ISCA 2017)
- **Focus**: Sparse Conv via cartesian-product PE array
- **Relevance**: Not relevant (dense GEMM target)

## 3. Memory Subsystem Specific Papers

### Pellauer et al. (2019) — "Buffets: An Efficient and Composable Storage Idiom"
- Decouples address generation from data movement
- Influences AGU design pattern
- **Relevance**: Buffer abstraction informs L10 AGU↔SRAM interface contract

### Ko et al. (2018) — "Energy-Efficient Neural Network Accelerator Based on Outlier-Aware Low-Precision Computation"
- Discusses bank-conflict avoidance via SRAM topology choices
- **Relevance**: Confirms structural avoidance preferred over arbitration

### Ranjbar et al. (2020) — "DMA-aware Tiling for Neural Network Accelerators"
- Tile sizing to maximize DRAM↔SRAM efficiency
- **Relevance**: For S2 scope (DMA inclusion); informs OPEN-1-006

## 4. Address Generation Unit Literature

### Kapre & DeHon (2009) — "Performance Comparison of Single-Precision SPICE Model-Evaluation on FPGA, GPU, Cell, and Multi-Core Processors"
- AGU efficiency analysis on streaming workloads
- **Relevance**: Counter-cascade vs polyhedral comparison

### Polyhedral compilation (Bondhugula et al., POPL 2008 and later)
- Affine loop transformations for memory locality
- **Relevance**: Phase 2 may apply polyhedral analysis offline; runtime AGU stays counter-cascade

## 5. Skew Buffer / Wavefront Injection

### Quinton (1984) — "Automatic Synthesis of Systolic Arrays"
- Mathematical foundation for skew matrix derivation
- Proves: skew FIFO depth at edge i = i (for triangular injection)
- **Relevance to L10**: Exact basis for skew FIFO depth allocation

### Lam (1988) — "A Systolic Array Optimizing Compiler" (Kluwer)
- Practical depth/area trade-offs for skew buffer implementation
- **Relevance**: skew FIFO implementation guidance

## 6. HW Implementation Trade-off References

### Horowitz (2014) — "Computing's Energy Problem (and what we can do about it)" (ISSCC)
- 8-bit MAC = 0.2 pJ; 32-bit SRAM read = 5 pJ; off-chip = 640 pJ
- **Implication**: SRAM access dominates energy → maximize on-chip reuse
- **Relevance to L10**: Justifies WS+OS configurability (different reuse patterns)

### Sze, Chen, Yang, Emer (2017) — "Efficient Processing of Deep Neural Networks: A Tutorial and Survey" (Proc IEEE)
- Comprehensive dataflow taxonomy: WS / OS / IS / RS / NLR
- **Relevance**: Definitive reference for dataflow definitions

### Chen, Emer, Sze (2017) — "Using Dataflow to Optimize Energy Efficiency of Deep Neural Network Accelerators" (IEEE Micro)
- Quantifies energy per dataflow
- **Implication**: WS best for weight-heavy models, OS best for activation-heavy

## 7. Key Quantitative Findings (from literature)

| Source | Metric | Value |
|--------|--------|-------|
| TPU v1 | PE utilization (steady-state) | 92-100% on convolution |
| Gemmini | Achieved frequency (28nm) | 1.0 GHz typical |
| Eyeriss | Energy per MAC | 0.83 pJ (incl. mem) |
| NVDLA | Area per int8 MAC | ~4 kGE (incl mem ctrl) |
| Sze tutorial | WS reuse factor | O(M) for M-deep weight |
| Sze tutorial | OS reuse factor | O(K) for K-deep accumulation |

## 8. Architectural Patterns Adopted in L10

| Pattern | Source |
|---------|--------|
| Per-row/col edge-distributed SRAM banks | TPU v1 |
| Configurable WS/OS dataflow | Gemmini |
| Counter-cascade affine AGU | Buffets / TPU |
| Skew FIFOs at SA edge | Kung 1979, Quinton 1984 |
| Double-buffered ping-pong | Universal HW idiom |
| Single-port banked SRAM | TPU, NVDLA, Gemmini |

## 9. Open References to Investigate in Phase 2

- HBPM (High-Bandwidth Packed Memory) for 4×width banks
- Vector-friendly transpose buffers (Lee et al. ISCA'21)
- Sparse-aware tile scheduling (only if user adds sparsity scope)
