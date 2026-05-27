/* tiling_engine_ref.c
 *
 * Implementation of the C reference model for the Memory Subsystem Data Tiling
 * Engine. See tiling_engine_ref.h for interface contract and REQ traceability.
 *
 * Design notes:
 *   - The model is purely functional. It does not simulate clock cycles,
 *     pipeline stages, or RTL handshakes. It produces the bitexact byte
 *     sequence that the RTL pipeline must emit at the SA edge, and the byte
 *     write order that the RTL must produce to the output bank group.
 *   - The "cycle" abstraction here is a logical compute-step: one step
 *     advances the innermost AGU loop by one tick.
 *   - Bank-conflict detection: each compute step records (bank, addr) for all
 *     16 read lanes; if any two lanes match, bank_conflict_events++. By
 *     edge-distributed banking design, this should NEVER happen (REQ-F-002).
 *   - Skew FIFO modeling: per-row queue of depth row_idx for activations,
 *     per-col queue of depth col_idx for weights. On each step, push from
 *     SRAM-read result, pop to SA-edge capture.
 */

#include "tiling_engine_ref.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>

/* ------------------------------------------------------------------------- */
/* External memory abstraction (flat byte arrays, fill-agent-controlled).    */
/* ------------------------------------------------------------------------- */

#define ACT_BANK_DEPTH 65536u   /* 64 KiB per bank */
#define WGT_BANK_DEPTH 65536u
#define OUT_BANK_DEPTH 65536u   /* depth-doubled in real HW; logical model uses one half */
#define MAX_N          REF_N_MAX

/* Per-bank backing store. Two buffer halves per bank are NOT modeled here
 * because the reference model operates on a single tile at a time; the caller
 * is responsible for ensuring data is in the correct buffer half before
 * configure().
 */
static int8_t   g_act_mem[MAX_N][ACT_BANK_DEPTH];
static int8_t   g_wgt_mem[MAX_N][WGT_BANK_DEPTH];
static int32_t  g_out_mem[MAX_N][OUT_BANK_DEPTH];

void ext_mem_act_read(uint32_t bank, uint32_t addr, int8_t *out)
{
    assert(bank < MAX_N);
    assert(addr < ACT_BANK_DEPTH);
    *out = g_act_mem[bank][addr];
}

void ext_mem_wgt_read(uint32_t bank, uint32_t addr, int8_t *out)
{
    assert(bank < MAX_N);
    assert(addr < WGT_BANK_DEPTH);
    *out = g_wgt_mem[bank][addr];
}

void ext_mem_out_write(uint32_t bank, uint32_t addr, int32_t value)
{
    assert(bank < MAX_N);
    assert(addr < OUT_BANK_DEPTH);
    g_out_mem[bank][addr] = value;
}

void ext_mem_act_write(uint32_t bank, uint32_t addr, int8_t value)
{
    assert(bank < MAX_N);
    assert(addr < ACT_BANK_DEPTH);
    g_act_mem[bank][addr] = value;
}

void ext_mem_wgt_write(uint32_t bank, uint32_t addr, int8_t value)
{
    assert(bank < MAX_N);
    assert(addr < WGT_BANK_DEPTH);
    g_wgt_mem[bank][addr] = value;
}

void ext_mem_out_read(uint32_t bank, uint32_t addr, int32_t *out)
{
    assert(bank < MAX_N);
    assert(addr < OUT_BANK_DEPTH);
    *out = g_out_mem[bank][addr];
}

/* ------------------------------------------------------------------------- */
/* Internal state                                                            */
/* ------------------------------------------------------------------------- */

static tile_descriptor_t g_cfg;
static int g_configured = 0;

/* Per-row/col skew FIFOs for activations and weights.
 * Implemented as fixed-capacity ring buffers of bytes.
 * Capacity = MAX_N (sufficient for largest depth = N-1).
 */
typedef struct {
    int8_t  data[MAX_N + 1];
    int     head;
    int     tail;
    int     depth_target;  /* desired latency in steps (= row_idx or col_idx) */
    int     occupancy;
} skew_fifo_t;

static skew_fifo_t g_act_fifo[MAX_N];
static skew_fifo_t g_wgt_fifo[MAX_N];

static void fifo_reset(skew_fifo_t *f, int depth_target)
{
    f->head = f->tail = 0;
    f->depth_target = depth_target;
    f->occupancy = 0;
    memset(f->data, 0, sizeof(f->data));
}

static void fifo_push(skew_fifo_t *f, int8_t v)
{
    f->data[f->tail] = v;
    f->tail = (f->tail + 1) % (MAX_N + 1);
    f->occupancy++;
}

static int8_t fifo_pop(skew_fifo_t *f)
{
    int8_t v = f->data[f->head];
    f->head = (f->head + 1) % (MAX_N + 1);
    f->occupancy--;
    return v;
}

/* ------------------------------------------------------------------------- */
/* Reset / configure                                                         */
/* ------------------------------------------------------------------------- */

void tiling_engine_ref_reset(void)
{
    memset(&g_cfg, 0, sizeof(g_cfg));
    for (int i = 0; i < MAX_N; ++i) {
        fifo_reset(&g_act_fifo[i], 0);
        fifo_reset(&g_wgt_fifo[i], 0);
    }
    g_configured = 0;
}

void tiling_engine_ref_configure(const tile_descriptor_t *cfg)
{
    assert(cfg != NULL);
    g_cfg = *cfg;
    if (g_cfg.N == 0) g_cfg.N = 16;
    assert(g_cfg.N <= MAX_N);
    /* Initialize FIFOs: act-row i has depth i, wgt-col j has depth j. */
    for (uint32_t i = 0; i < g_cfg.N; ++i) {
        fifo_reset(&g_act_fifo[i], (int)i);
        fifo_reset(&g_wgt_fifo[i], (int)i);
    }
    g_configured = 1;
}

/* ------------------------------------------------------------------------- */
/* Bank-conflict detector                                                    */
/* ------------------------------------------------------------------------- */

static int detect_bank_conflict(const uint32_t *banks, const uint32_t *addrs,
                                int n)
{
    /* Edge-distributed: lane k uses bank k. By construction, banks[k] == k for
     * all k in [0, N-1]. Any duplicate (bank, addr) across lanes indicates a
     * topology bug.
     */
    for (int i = 0; i < n; ++i) {
        for (int j = i + 1; j < n; ++j) {
            if (banks[i] == banks[j] && addrs[i] == addrs[j]) return 1;
        }
    }
    return 0;
}

/* ------------------------------------------------------------------------- */
/* AGU address generators                                                    */
/* ------------------------------------------------------------------------- */

/* Activation address for SA row 'r' at compute step (m, n, k, b).
 * Activation layout assumed: act[batch, m, k] indexed via base + b*sb + m*sm + k*sk.
 * The activation feeding SA row=r corresponds to the r-th row of the M tile,
 * and follows the K dimension as the inner loop in WS mode.
 *
 * In edge-distributed banking, row r uses bank r and the per-bank address
 * encodes the (m_offset, k) tuple. For WS mode innermost K, address = act_base
 * + (m_outer_index)*stride_M + r * stride_M + k * stride_K. We assume row r
 * provides the activation row `r` of the tile (i.e., m local index = r).
 */
static void agu_act_addrs_ws(uint32_t m_block, uint32_t k, uint32_t batch,
                             uint32_t *banks, uint32_t *addrs, uint32_t N)
{
    for (uint32_t r = 0; r < N; ++r) {
        banks[r] = r;
        addrs[r] = (g_cfg.act_base
                  + batch * g_cfg.act_stride_batch
                  + (m_block * N + r) * g_cfg.act_stride_M
                  + k * g_cfg.act_stride_K) & 0xFFFFu;
    }
}

/* Weight address for SA col 'c' at step (n_block, k, batch).
 * Weight feeding SA col=c is wgt[batch, k, n_block*N + c].
 */
static void agu_wgt_addrs_ws(uint32_t n_block, uint32_t k, uint32_t batch,
                             uint32_t *banks, uint32_t *addrs, uint32_t N)
{
    for (uint32_t c = 0; c < N; ++c) {
        banks[c] = c;
        addrs[c] = (g_cfg.wgt_base
                  + batch * g_cfg.wgt_stride_batch
                  + k * g_cfg.wgt_stride_K
                  + (n_block * N + c) * g_cfg.wgt_stride_N) & 0xFFFFu;
    }
}

/* OS-mode AGU mirrors WS but with K as innermost; for this functional model
 * the address formulas are identical (the difference is loop order, which is
 * controlled by the caller scheduling).
 */
#define agu_act_addrs_os agu_act_addrs_ws
#define agu_wgt_addrs_os agu_wgt_addrs_ws

/* Output write address for SA col 'c' at step (m_block, n_block, batch). */
static void agu_out_addrs(uint32_t m_block, uint32_t n_block, uint32_t batch,
                          uint32_t m_local,
                          uint32_t *banks, uint32_t *addrs, uint32_t N)
{
    for (uint32_t c = 0; c < N; ++c) {
        banks[c] = c;
        addrs[c] = (g_cfg.out_base
                  + batch * g_cfg.out_stride_batch
                  + (m_block * N + m_local) * g_cfg.out_stride_M
                  + (n_block * N + c) * g_cfg.out_stride_N) & 0xFFFFu;
    }
}

/* ------------------------------------------------------------------------- */
/* Run one tile                                                              */
/* ------------------------------------------------------------------------- */

uint64_t tiling_engine_ref_compute_cycles(void)
{
    if (!g_configured) return 0;
    /* compute steps = ceil(M/N) * ceil(N/N) * K * batch (one step per K iter
     * in WS mode; one K-reduction per (M,N) PE in OS mode). For a tile that
     * already fits exactly into one SA pass (M=N=N_dim), compute_cycles ≈
     * tile_K * batch.
     */
    uint32_t m_blocks = (g_cfg.tile_M + g_cfg.N - 1) / g_cfg.N;
    uint32_t n_blocks = (g_cfg.tile_N + g_cfg.N - 1) / g_cfg.N;
    return (uint64_t)m_blocks * n_blocks * g_cfg.tile_K * g_cfg.tile_batch;
}

int tiling_engine_ref_run_tile(int8_t  capture_act_seq[][REF_N_MAX],
                               int8_t  capture_wgt_seq[][REF_N_MAX],
                               int32_t capture_out_seq[][REF_N_MAX],
                               size_t  capture_max_steps,
                               bandwidth_report_t *report)
{
    if (!g_configured) return 1;

    bandwidth_report_t local;
    memset(&local, 0, sizeof(local));

    const uint32_t N = g_cfg.N;
    const uint32_t M = g_cfg.tile_M;
    const uint32_t Nn = g_cfg.tile_N;
    const uint32_t K = g_cfg.tile_K;
    const uint32_t B = g_cfg.tile_batch;

    const uint32_t m_blocks = (M + N - 1) / N;
    const uint32_t n_blocks = (Nn + N - 1) / N;

    /* PE register file (NxN INT32) for OS mode accumulators. */
    int32_t pe_acc[MAX_N][MAX_N];

    size_t capture_step = 0;

    for (uint32_t b = 0; b < B; ++b) {
        for (uint32_t mb = 0; mb < m_blocks; ++mb) {
            for (uint32_t nb = 0; nb < n_blocks; ++nb) {

                /* Initialize accumulators. */
                memset(pe_acc, 0, sizeof(pe_acc));

                /* Reset skew FIFOs at tile boundary (REQ-F-005 ac3). */
                for (uint32_t i = 0; i < N; ++i) {
                    fifo_reset(&g_act_fifo[i], (int)i);
                    fifo_reset(&g_wgt_fifo[i], (int)i);
                }

                for (uint32_t k = 0; k < K; ++k) {
                    /* AGU emits N+N read addresses. */
                    uint32_t a_banks[MAX_N], a_addrs[MAX_N];
                    uint32_t w_banks[MAX_N], w_addrs[MAX_N];
                    if (g_cfg.mode == DATAFLOW_WS) {
                        agu_act_addrs_ws(mb, k, b, a_banks, a_addrs, N);
                        agu_wgt_addrs_ws(nb, k, b, w_banks, w_addrs, N);
                    } else {
                        agu_act_addrs_os(mb, k, b, a_banks, a_addrs, N);
                        agu_wgt_addrs_os(nb, k, b, w_banks, w_addrs, N);
                    }

                    /* Bank conflict checks (REQ-F-002). */
                    if (detect_bank_conflict(a_banks, a_addrs, (int)N))
                        local.bank_conflict_events++;
                    if (detect_bank_conflict(w_banks, w_addrs, (int)N))
                        local.bank_conflict_events++;

                    /* SRAM reads. */
                    int8_t a_data[MAX_N], w_data[MAX_N];
                    for (uint32_t r = 0; r < N; ++r) {
                        ext_mem_act_read(a_banks[r], a_addrs[r], &a_data[r]);
                        ext_mem_wgt_read(w_banks[r], w_addrs[r], &w_data[r]);
                    }
                    local.total_act_reads += N;
                    local.total_wgt_reads += N;
                    local.total_act_bytes += N;
                    local.total_wgt_bytes += N;

                    /* Push into skew FIFOs. */
                    for (uint32_t r = 0; r < N; ++r) {
                        fifo_push(&g_act_fifo[r], a_data[r]);
                        fifo_push(&g_wgt_fifo[r], w_data[r]);
                        if (g_act_fifo[r].occupancy > MAX_N + 1)
                            local.skew_fifo_overflow++;
                        if (g_wgt_fifo[r].occupancy > MAX_N + 1)
                            local.skew_fifo_overflow++;
                        if ((uint64_t)g_act_fifo[r].occupancy > local.skew_fifo_max_occupancy)
                            local.skew_fifo_max_occupancy = g_act_fifo[r].occupancy;
                    }

                    /* Pop from skew FIFOs once they reach target depth.
                     * Row r pops once occupancy > depth_target (= r).
                     * Row 0 passes through immediately.
                     */
                    int8_t skewed_act[MAX_N] = {0}, skewed_wgt[MAX_N] = {0};
                    int    valid_act[MAX_N] = {0}, valid_wgt[MAX_N] = {0};
                    for (uint32_t r = 0; r < N; ++r) {
                        if (g_act_fifo[r].occupancy > g_act_fifo[r].depth_target) {
                            skewed_act[r] = fifo_pop(&g_act_fifo[r]);
                            valid_act[r] = 1;
                        }
                        if (g_wgt_fifo[r].occupancy > g_wgt_fifo[r].depth_target) {
                            skewed_wgt[r] = fifo_pop(&g_wgt_fifo[r]);
                            valid_wgt[r] = 1;
                        }
                    }

                    /* Capture the byte stream (bitexact comparison target). */
                    if (capture_act_seq && capture_step < capture_max_steps) {
                        for (uint32_t r = 0; r < N; ++r)
                            capture_act_seq[capture_step][r] = skewed_act[r];
                    }
                    if (capture_wgt_seq && capture_step < capture_max_steps) {
                        for (uint32_t c = 0; c < N; ++c)
                            capture_wgt_seq[capture_step][c] = skewed_wgt[c];
                    }

                    /* Functional MAC: in OS mode each PE accumulates.
                     * In WS mode the same model is used; the only operational
                     * difference is which side is held stationary, which
                     * doesn't affect the resulting MAC sum at tile end.
                     */
                    for (uint32_t r = 0; r < N; ++r) {
                        if (!valid_act[r]) continue;
                        for (uint32_t c = 0; c < N; ++c) {
                            if (!valid_wgt[c]) continue;
                            pe_acc[r][c] += (int32_t)skewed_act[r] * (int32_t)skewed_wgt[c];
                        }
                    }
                    capture_step++;
                    local.total_compute_cycles++;
                }

                /* Drain phase: emit output for this (m_block, n_block, batch).
                 * For each row m_local (0..N-1), produce N column outputs.
                 */
                for (uint32_t r = 0; r < N; ++r) {
                    if (mb * N + r >= M) break;  /* edge of tile */
                    uint32_t o_banks[MAX_N], o_addrs[MAX_N];
                    agu_out_addrs(mb, nb, b, r, o_banks, o_addrs, N);
                    for (uint32_t c = 0; c < N; ++c) {
                        if (nb * N + c >= Nn) continue;
                        ext_mem_out_write(o_banks[c], o_addrs[c], pe_acc[r][c]);
                        if (capture_out_seq && capture_step < capture_max_steps)
                            capture_out_seq[capture_step][c] = pe_acc[r][c];
                        local.total_out_writes++;
                        local.total_out_bytes += sizeof(int32_t);
                    }
                    capture_step++;
                }
            } /* nb */
        } /* mb */
    } /* batch */

    /* Estimate fill cycles: assume external fill BW = 64 bits / cycle.
     * Total fill bytes per tile = 2 * (M*K) (act+wgt INT8). For ping-pong
     * coverage, fill_cycles = total_fill_bytes / 8 (for 64-bit AXI).
     */
    uint64_t fill_bytes = (uint64_t)M * K * 2;  /* act+wgt */
    local.total_fill_cycles_est = (fill_bytes + 7u) / 8u;

    if (report) *report = local;
    return 0;
}

/* ------------------------------------------------------------------------- */
/* Bandwidth report dumper                                                   */
/* ------------------------------------------------------------------------- */

void tiling_engine_ref_dump_report_json(const bandwidth_report_t *r,
                                        const tile_descriptor_t *cfg,
                                        const char *path)
{
    FILE *f = fopen(path, "w");
    if (!f) {
        fprintf(stderr, "tiling_engine_ref: cannot open %s for write\n", path);
        return;
    }
    fprintf(f, "{\n");
    fprintf(f, "  \"$schema\": \"internal/bandwidth-report-v1\",\n");
    fprintf(f, "  \"phase\": \"phase-2-architecture\",\n");
    fprintf(f, "  \"design\": \"Memory Subsystem Data Tiling Engine\",\n");
    fprintf(f, "  \"tile\": {\n");
    fprintf(f, "    \"M\": %u, \"N\": %u, \"K\": %u, \"batch\": %u, \"sa_dim\": %u,\n",
            cfg->tile_M, cfg->tile_N, cfg->tile_K, cfg->tile_batch, cfg->N);
    fprintf(f, "    \"mode\": \"%s\"\n", cfg->mode == DATAFLOW_WS ? "WS" : "OS");
    fprintf(f, "  },\n");
    fprintf(f, "  \"counters\": {\n");
    fprintf(f, "    \"total_act_reads\": %llu,\n", (unsigned long long)r->total_act_reads);
    fprintf(f, "    \"total_wgt_reads\": %llu,\n", (unsigned long long)r->total_wgt_reads);
    fprintf(f, "    \"total_out_writes\": %llu,\n", (unsigned long long)r->total_out_writes);
    fprintf(f, "    \"total_act_bytes\": %llu,\n", (unsigned long long)r->total_act_bytes);
    fprintf(f, "    \"total_wgt_bytes\": %llu,\n", (unsigned long long)r->total_wgt_bytes);
    fprintf(f, "    \"total_out_bytes\": %llu,\n", (unsigned long long)r->total_out_bytes);
    fprintf(f, "    \"total_compute_cycles\": %llu,\n", (unsigned long long)r->total_compute_cycles);
    fprintf(f, "    \"total_fill_cycles_est\": %llu,\n", (unsigned long long)r->total_fill_cycles_est);
    fprintf(f, "    \"skew_fifo_max_occupancy\": %llu,\n", (unsigned long long)r->skew_fifo_max_occupancy);
    fprintf(f, "    \"bank_conflict_events\": %u,\n", r->bank_conflict_events);
    fprintf(f, "    \"skew_fifo_overflow\": %u,\n", r->skew_fifo_overflow);
    fprintf(f, "    \"skew_fifo_underflow\": %u\n", r->skew_fifo_underflow);
    fprintf(f, "  },\n");
    /* Derived fields. */
    double pe_util = 0.0;
    if (r->total_compute_cycles > 0 && r->total_fill_cycles_est > 0) {
        double cc = (double)r->total_compute_cycles;
        double fc = (double)r->total_fill_cycles_est;
        pe_util = (cc >= fc) ? 1.0 : (cc / fc);
    }
    fprintf(f, "  \"derived\": {\n");
    fprintf(f, "    \"steady_state_pe_utilization_estimate\": %.4f,\n", pe_util);
    fprintf(f, "    \"compute_bound\": %s,\n",
            r->total_compute_cycles >= r->total_fill_cycles_est ? "true" : "false");
    fprintf(f, "    \"internal_compute_bw_bytes_per_cycle\": 128,\n");
    fprintf(f, "    \"external_fill_bw_bytes_per_cycle_required\": 96\n");
    fprintf(f, "  }\n");
    fprintf(f, "}\n");
    fclose(f);
}
