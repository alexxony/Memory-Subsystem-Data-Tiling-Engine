/* main.c — runs a representative tile through the reference model and
 * generates docs/phase-2-architecture/bandwidth_report.json.
 */

#include "tiling_engine_ref.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int8_t  cap_act[8192][REF_N_MAX];
static int8_t  cap_wgt[8192][REF_N_MAX];
static int32_t cap_out[8192][REF_N_MAX];

int main(int argc, char **argv)
{
    /* Initialize banks with a small deterministic pattern.
     * act[bank][addr] = (int8_t)((bank * 7 + addr) & 0x7F);
     * wgt[bank][addr] = (int8_t)((bank * 5 + addr) & 0x7F);
     */
    for (uint32_t bank = 0; bank < 16; ++bank) {
        for (uint32_t addr = 0; addr < 4096; ++addr) {
            ext_mem_act_write(bank, addr, (int8_t)((bank * 7 + addr) & 0x7F));
            ext_mem_wgt_write(bank, addr, (int8_t)((bank * 5 + addr) & 0x7F));
        }
    }

    tile_descriptor_t cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.tile_M = 16;
    cfg.tile_N = 16;
    cfg.tile_K = 64;
    cfg.tile_batch = 1;
    cfg.mode = DATAFLOW_WS;
    cfg.act_base = 0;
    cfg.act_stride_M = 64;
    cfg.act_stride_K = 1;
    cfg.act_stride_batch = 1024;
    cfg.wgt_base = 0;
    cfg.wgt_stride_K = 16;
    cfg.wgt_stride_N = 1;
    cfg.wgt_stride_batch = 1024;
    cfg.out_base = 0;
    cfg.out_stride_M = 16;
    cfg.out_stride_N = 1;
    cfg.out_stride_batch = 256;
    cfg.N = 16;

    tiling_engine_ref_reset();
    tiling_engine_ref_configure(&cfg);

    bandwidth_report_t rep;
    int rc = tiling_engine_ref_run_tile(cap_act, cap_wgt, cap_out, 8192, &rep);
    if (rc != 0) {
        fprintf(stderr, "run_tile failed: %d\n", rc);
        return 1;
    }

    const char *out_path = (argc > 1) ? argv[1]
                          : "docs/phase-2-architecture/bandwidth_report.json";
    tiling_engine_ref_dump_report_json(&rep, &cfg, out_path);

    printf("[refc] tile complete\n");
    printf("       compute_cycles    = %llu\n", (unsigned long long)rep.total_compute_cycles);
    printf("       fill_cycles_est   = %llu\n", (unsigned long long)rep.total_fill_cycles_est);
    printf("       bank_conflicts    = %u (must be 0)\n", rep.bank_conflict_events);
    printf("       skew_overflow     = %u (must be 0)\n", rep.skew_fifo_overflow);
    printf("       output -> %s\n", out_path);

    if (rep.bank_conflict_events != 0) return 2;
    if (rep.skew_fifo_overflow != 0) return 3;
    return 0;
}
