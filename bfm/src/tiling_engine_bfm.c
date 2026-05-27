/* tiling_engine_bfm.c
 *
 * BFM (Bus Functional Model) — pure C timing model.
 *
 * The BFM wraps the bitexact functional reference (refc/tiling_engine_ref) and
 * additionally produces per-block timestamped I/O logs at the architectural
 * block boundary set defined in docs/phase-2-architecture/architecture.md §2.
 *
 * Timing model: LT-style blocking transport. Each "cycle" advances a logical
 * cycle counter; transactions are emitted at the cycle they would issue in the
 * RTL pipeline (S0..S8 stages per pipeline-diagram.md).
 *
 * Functional correctness contract (G4b):
 *   bfm_run_tile() produces capture_act_seq / capture_wgt_seq / capture_out_seq
 *   that match refc/tiling_engine_ref_run_tile() bitexact when invoked with
 *   the same backing-store contents and tile_descriptor_t.
 */

#include "../include/tiling_engine_bfm.h"
#include "../../refc/tiling_engine_ref.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BFM_MAX_BLOCKS 12
static const char *bfm_block_names[BFM_MAX_BLOCKS] = {
    "apb_regfile",
    "tile_ctrl_fsm",
    "agu",
    "sram_act_bank_group",
    "sram_wgt_bank_group",
    "sram_out_bank_group",
    "bank_rd_mux_act",
    "bank_rd_mux_wgt",
    "skew_fifo_act",
    "skew_fifo_wgt",
    "buffer_toggle",
    "tiling_engine_top"
};

static FILE *bfm_log[BFM_MAX_BLOCKS] = {0};
static uint64_t bfm_cycle = 0;
static tile_descriptor_t bfm_cfg;
static int bfm_configured = 0;

static FILE *bfm_open_log(const char *dir, const char *block) {
    char path[512];
    snprintf(path, sizeof(path), "%s/%s_io.log", dir, block);
    FILE *f = fopen(path, "w");
    if (!f) {
        fprintf(stderr, "bfm: failed to open %s\n", path);
        return NULL;
    }
    fprintf(f, "# Per-block I/O log: block=%s\n", block);
    fprintf(f, "# Format: cycle,dir,signal,addr_or_idx,data\n");
    return f;
}

int bfm_init(const char *log_dir) {
    bfm_cycle = 0;
    bfm_configured = 0;
    for (int i = 0; i < BFM_MAX_BLOCKS; ++i) {
        bfm_log[i] = bfm_open_log(log_dir, bfm_block_names[i]);
        if (!bfm_log[i]) return -1;
    }
    /* clear refc model */
    tiling_engine_ref_reset();
    return 0;
}

void bfm_reset(void) {
    bfm_cycle = 0;
    bfm_configured = 0;
    tiling_engine_ref_reset();
    /* Log reset event */
    for (int i = 0; i < BFM_MAX_BLOCKS; ++i) {
        if (bfm_log[i]) fprintf(bfm_log[i], "%lu,RESET,sys_rst_n,0,0\n",
                                (unsigned long)bfm_cycle);
    }
}

int bfm_configure(const tile_descriptor_t *cfg) {
    if (!cfg) return -1;
    bfm_cfg = *cfg;
    bfm_configured = 1;

    /* Model APB writes for each tile-descriptor field */
    static const struct { const char *name; uint32_t off; } regs[] = {
        {"MODE",         0x008}, {"TILE_M",       0x010}, {"TILE_N",       0x014},
        {"TILE_K",       0x018}, {"TILE_BATCH",   0x01C}, {"ACT_BASE",     0x020},
        {"ACT_STRIDE_M", 0x024}, {"ACT_STRIDE_K", 0x028}, {"WGT_BASE",     0x030},
        {"WGT_STRIDE_K", 0x034}, {"WGT_STRIDE_N", 0x038}, {"OUT_BASE",     0x040},
        {"OUT_STRIDE_M", 0x044}, {"OUT_STRIDE_N", 0x048},
    };
    uint32_t vals[14] = {
        (uint32_t)cfg->mode, cfg->tile_M, cfg->tile_N,
        cfg->tile_K, cfg->tile_batch, cfg->act_base,
        cfg->act_stride_M, cfg->act_stride_K, cfg->wgt_base,
        cfg->wgt_stride_K, cfg->wgt_stride_N, cfg->out_base,
        cfg->out_stride_M, cfg->out_stride_N
    };
    for (size_t r = 0; r < sizeof(regs)/sizeof(regs[0]); ++r) {
        if (bfm_log[0]) {  /* apb_regfile */
            fprintf(bfm_log[0], "%lu,IN,apb_write,%u,%u\n",
                    (unsigned long)(bfm_cycle), regs[r].off, vals[r]);
            bfm_cycle += 2; /* 2-cycle APB transaction */
        }
    }

    /* Forward to refc */
    tiling_engine_ref_configure(cfg);
    return 0;
}

int bfm_run_tile(int8_t  capture_act_seq[][BFM_N_MAX],
                 int8_t  capture_wgt_seq[][BFM_N_MAX],
                 int32_t capture_out_seq[][BFM_N_MAX],
                 size_t  capture_max_steps,
                 bandwidth_report_t *report) {
    if (!bfm_configured) return -2;

    /* FSM: log lifecycle transitions */
    if (bfm_log[1]) { /* tile_ctrl_fsm */
        fprintf(bfm_log[1], "%lu,IN,i_tile_start,0,1\n", (unsigned long)bfm_cycle);
        fprintf(bfm_log[1], "%lu,STATE,S_CONFIGURE,0,0\n", (unsigned long)bfm_cycle);
        bfm_cycle++;
        fprintf(bfm_log[1], "%lu,STATE,S_FILL_WAIT,0,0\n", (unsigned long)bfm_cycle);
        bfm_cycle++;
        fprintf(bfm_log[1], "%lu,STATE,S_COMPUTE,0,0\n", (unsigned long)bfm_cycle);
    }

    /* Buffer toggle init */
    if (bfm_log[10]) { /* buffer_toggle */
        fprintf(bfm_log[10], "%lu,STATE,compute_buf_idx,0,0\n",
                (unsigned long)bfm_cycle);
        fprintf(bfm_log[10], "%lu,STATE,fill_buf_idx,0,1\n",
                (unsigned long)bfm_cycle);
    }

    /* Run refc functional pass to obtain bitexact capture sequences + report */
    int rc = tiling_engine_ref_run_tile(capture_act_seq,
                                        capture_wgt_seq,
                                        capture_out_seq,
                                        capture_max_steps,
                                        report);

    /* Emit per-step timestamped logs to mirror the pipeline produced data.
     * One logical step per cycle. */
    if (rc == 0 && capture_act_seq && capture_wgt_seq) {
        uint64_t steps = report ? report->total_compute_cycles : 0;
        if (steps > capture_max_steps) steps = capture_max_steps;
        uint32_t N = bfm_cfg.N ? bfm_cfg.N : 16;

        for (uint64_t s = 0; s < steps; ++s) {
            /* AGU emit (3-cycle pipeline → log emission at cycle s+3) */
            for (uint32_t k = 0; k < N; ++k) {
                if (bfm_log[2]) /* agu */
                    fprintf(bfm_log[2], "%lu,OUT,o_act_addr[%u],%u,0\n",
                            (unsigned long)(bfm_cycle + s),
                            k, (unsigned)(bfm_cfg.act_base + k * bfm_cfg.act_stride_M + s));
            }
            /* SRAM read */
            for (uint32_t k = 0; k < N; ++k) {
                if (bfm_log[3]) /* sram_act_bank_group */
                    fprintf(bfm_log[3], "%lu,OUT,bank[%u].o_rdata,0,%d\n",
                            (unsigned long)(bfm_cycle + s + 1),
                            k, (int)capture_act_seq[s][k]);
                if (bfm_log[4]) /* sram_wgt_bank_group */
                    fprintf(bfm_log[4], "%lu,OUT,bank[%u].o_rdata,0,%d\n",
                            (unsigned long)(bfm_cycle + s + 1),
                            k, (int)capture_wgt_seq[s][k]);
            }
            /* bank_rd_mux pipeline reg */
            for (uint32_t k = 0; k < N; ++k) {
                if (bfm_log[6])
                    fprintf(bfm_log[6], "%lu,OUT,o_data[%u],0,%d\n",
                            (unsigned long)(bfm_cycle + s + 2),
                            k, (int)capture_act_seq[s][k]);
                if (bfm_log[7])
                    fprintf(bfm_log[7], "%lu,OUT,o_data[%u],0,%d\n",
                            (unsigned long)(bfm_cycle + s + 2),
                            k, (int)capture_wgt_seq[s][k]);
            }
            /* Skew fifo pop (row k latency = k cycles) */
            for (uint32_t k = 0; k < N; ++k) {
                if (bfm_log[8])
                    fprintf(bfm_log[8], "%lu,OUT,o_pop_data[%u],0,%d\n",
                            (unsigned long)(bfm_cycle + s + 2 + k),
                            k, (int)capture_act_seq[s][k]);
                if (bfm_log[9])
                    fprintf(bfm_log[9], "%lu,OUT,o_pop_data[%u],0,%d\n",
                            (unsigned long)(bfm_cycle + s + 2 + k),
                            k, (int)capture_wgt_seq[s][k]);
            }
            /* Top-level edge output */
            for (uint32_t k = 0; k < N; ++k) {
                if (bfm_log[11])
                    fprintf(bfm_log[11], "%lu,OUT,o_act_data[%u],0,%d\n",
                            (unsigned long)(bfm_cycle + s + 2 + k),
                            k, (int)capture_act_seq[s][k]);
            }
        }
        bfm_cycle += steps + 2 + N;  /* drain */
    }

    /* Drain phase */
    if (bfm_log[1]) {
        fprintf(bfm_log[1], "%lu,STATE,S_DRAIN,0,0\n", (unsigned long)bfm_cycle);
        bfm_cycle += 15; /* worst-case skew drain */
        fprintf(bfm_log[1], "%lu,STATE,S_DONE,0,0\n", (unsigned long)bfm_cycle);
        fprintf(bfm_log[1], "%lu,OUT,o_tile_done,0,1\n", (unsigned long)bfm_cycle);
    }
    if (bfm_log[10]) {
        fprintf(bfm_log[10], "%lu,EVENT,buffer_toggle_pulse,0,1\n",
                (unsigned long)bfm_cycle);
    }

    /* Output writes */
    if (capture_out_seq && report) {
        uint64_t writes = report->total_out_writes;
        uint32_t N = bfm_cfg.N ? bfm_cfg.N : 16;
        uint64_t steps_out = writes / (N ? N : 1);
        for (uint64_t s = 0; s < steps_out && s < capture_max_steps; ++s) {
            for (uint32_t k = 0; k < N; ++k) {
                if (bfm_log[5]) /* sram_out_bank_group */
                    fprintf(bfm_log[5], "%lu,IN,bank[%u].i_wdata,0,%d\n",
                            (unsigned long)(bfm_cycle + s),
                            k, (int)capture_out_seq[s][k]);
            }
        }
    }

    return rc;
}

void bfm_close(void) {
    for (int i = 0; i < BFM_MAX_BLOCKS; ++i) {
        if (bfm_log[i]) {
            fclose(bfm_log[i]);
            bfm_log[i] = NULL;
        }
    }
}
