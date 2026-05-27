/* tiling_engine_ref.h
 *
 * C functional reference model for the Memory Subsystem Data Tiling Engine.
 *
 * Phase 2 deliverable. No clock/reset semantics — this is a pure functional
 * model that emits the same data sequence (bitexact) that the RTL pipeline will
 * present at the SA edge, plus the same write order that the RTL will emit to
 * the output bank group.
 *
 * Models:
 *   - 4-loop affine AGU (M / N / K / batch), WS and OS dataflows
 *   - 16x16 systolic array dimension (parameterized N, default 16)
 *   - Diagonal skew injection (per-row/per-col FIFO depth = row_idx / col_idx)
 *   - Ping-pong buffer toggle (logical only — caller passes which buffer to use)
 *   - INT8 act/wgt, INT32 acc datatype
 *
 * NOT modeled (out of scope, per Phase 1/2 OPEN resolutions):
 *   - AXI4 DMA controller (OPEN-1-006: excluded)
 *   - im2col on-the-fly Conv2D (OPEN-1-007: excluded)
 *   - Cycle-accurate pipeline timing (this is a functional model)
 *
 * REQ traceability:
 *   - REQ-F-003 ac1: dataflow_mode encodes WS=0, OS=1
 *   - REQ-F-003 ac2/ac3: WS reuses weights across tile_M; OS reuses acc across tile_K
 *   - REQ-F-004: AGU emits N addresses/cycle for each lane
 *   - REQ-F-005: skew injection geometry matches Kung 1979
 *   - REQ-F-009: SRAM accessed via single-port abstract (one address per call)
 */

#ifndef TILING_ENGINE_REF_H
#define TILING_ENGINE_REF_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#define REF_N_MAX 32  /* compile-time max for static arrays */

typedef enum {
    DATAFLOW_WS = 0,
    DATAFLOW_OS = 1
} dataflow_mode_t;

typedef struct {
    /* Tile descriptor (matches APB register map) */
    uint32_t tile_M;
    uint32_t tile_N;
    uint32_t tile_K;
    uint32_t tile_batch;
    dataflow_mode_t mode;
    uint32_t act_base;
    uint32_t act_stride_M;
    uint32_t act_stride_K;
    uint32_t act_stride_batch;
    uint32_t wgt_base;
    uint32_t wgt_stride_K;
    uint32_t wgt_stride_N;
    uint32_t wgt_stride_batch;
    uint32_t out_base;
    uint32_t out_stride_M;
    uint32_t out_stride_N;
    uint32_t out_stride_batch;
    uint32_t N;  /* SA dimension (default 16) */
} tile_descriptor_t;

/* Bandwidth report counters — populated during simulation. */
typedef struct {
    uint64_t total_act_reads;
    uint64_t total_wgt_reads;
    uint64_t total_out_writes;
    uint64_t total_act_bytes;
    uint64_t total_wgt_bytes;
    uint64_t total_out_bytes;
    uint64_t total_compute_cycles;     /* logical compute cycle count */
    uint64_t total_fill_cycles_est;    /* estimated fill cycles (workload-dependent) */
    uint64_t skew_fifo_max_occupancy;
    uint32_t bank_conflict_events;     /* must be 0 */
    uint32_t skew_fifo_overflow;       /* must be 0 */
    uint32_t skew_fifo_underflow;      /* must be 0 */
} bandwidth_report_t;

/* External-memory access stubs.
 *
 * These represent the abstract SRAM-fill interface (see ADR-001). The reference
 * model treats banks as flat byte arrays; bank conflicts are detected by
 * watching for two simultaneous reads to the same (bank, addr) tuple within one
 * logical AGU emission.
 *
 * Backing store sizes:
 *   act_mem:  N banks * 64 KiB * 2 buffer halves = 2 MiB at N=16
 *   wgt_mem:  same
 *   out_mem:  N banks * 64 KiB * 2 buffer halves = 2 MiB (32-bit width = 8 MiB)
 */
void ext_mem_act_read (uint32_t bank, uint32_t addr, int8_t  *out);
void ext_mem_wgt_read (uint32_t bank, uint32_t addr, int8_t  *out);
void ext_mem_out_write(uint32_t bank, uint32_t addr, int32_t  value);
void ext_mem_act_write(uint32_t bank, uint32_t addr, int8_t   value); /* fill-side */
void ext_mem_wgt_write(uint32_t bank, uint32_t addr, int8_t   value); /* fill-side */
void ext_mem_out_read (uint32_t bank, uint32_t addr, int32_t *out);   /* drain-side */

/* Reset / init — clears the model state. */
void tiling_engine_ref_reset(void);

/* Configure the model from APB-style descriptor. Must be called once before
 * tiling_engine_ref_run_tile().
 */
void tiling_engine_ref_configure(const tile_descriptor_t *cfg);

/* Run one tile end-to-end (compute + drain).
 *
 * Inputs come from ext_mem_act_read / ext_mem_wgt_read.
 * Outputs are written via ext_mem_out_write.
 *
 * Optional capture buffers (may be NULL):
 *   capture_act_seq[k][lane] = activation byte at logical compute step k for SA row=lane
 *   capture_wgt_seq[k][lane] = weight byte at logical compute step k for SA col=lane
 *   capture_out_seq[k][lane] = output INT32 at logical drain step k for SA col=lane
 *
 * Returns 0 on success, nonzero on parameter error.
 *
 * The capture sequence is the bitexact byte-stream that the RTL skew_fifo
 * outputs MUST match in cocotb-based comparison.
 */
int tiling_engine_ref_run_tile(int8_t   capture_act_seq[][REF_N_MAX],
                               int8_t   capture_wgt_seq[][REF_N_MAX],
                               int32_t  capture_out_seq[][REF_N_MAX],
                               size_t   capture_max_steps,
                               bandwidth_report_t *report);

/* Helper: compute expected number of compute cycles for current tile config. */
uint64_t tiling_engine_ref_compute_cycles(void);

/* Helper: emit JSON bandwidth report to stdout (for bandwidth_report.json). */
void tiling_engine_ref_dump_report_json(const bandwidth_report_t *r,
                                        const tile_descriptor_t *cfg,
                                        const char *path);

#ifdef __cplusplus
}
#endif

#endif /* TILING_ENGINE_REF_H */
