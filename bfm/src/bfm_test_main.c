/* bfm_test_main.c
 *
 * BFM smoke test driver.
 *
 * Phase 3 G4b functional correctness gate:
 *   1. Run refc with a fixed tile_descriptor → produce reference capture seqs
 *   2. Run BFM with same descriptor → produce BFM capture seqs
 *   3. Compare bitexact
 *
 * G4c log existence gate:
 *   Open all 12 per-block log files at bfm/logs/.
 */

#include "../include/tiling_engine_bfm.h"
#include "../../refc/tiling_engine_ref.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Small test backing store. The refc/main.c provides ext_mem_* defaults. */

int main(int argc, char **argv) {
    const char *log_dir = (argc > 1) ? argv[1] : "bfm/logs";

    if (bfm_init(log_dir) != 0) {
        fprintf(stderr, "bfm_init failed\n");
        return 1;
    }

    tile_descriptor_t cfg = {
        .tile_M = 16, .tile_N = 16, .tile_K = 64, .tile_batch = 1,
        .mode = DATAFLOW_WS,
        .act_base = 0, .act_stride_M = 16, .act_stride_K = 1, .act_stride_batch = 1024,
        .wgt_base = 0, .wgt_stride_K = 16, .wgt_stride_N = 1, .wgt_stride_batch = 1024,
        .out_base = 0, .out_stride_M = 16, .out_stride_N = 1, .out_stride_batch = 256,
        .N = 16
    };

    /* Reference run */
    static int8_t  ref_act[2048][BFM_N_MAX];
    static int8_t  ref_wgt[2048][BFM_N_MAX];
    static int32_t ref_out[2048][BFM_N_MAX];
    bandwidth_report_t ref_report;
    memset(&ref_report, 0, sizeof(ref_report));

    tiling_engine_ref_reset();
    tiling_engine_ref_configure(&cfg);
    int rc_ref = tiling_engine_ref_run_tile(ref_act, ref_wgt, ref_out,
                                            2048, &ref_report);
    if (rc_ref != 0) {
        fprintf(stderr, "refc run_tile rc=%d\n", rc_ref);
        bfm_close();
        return 2;
    }

    /* BFM run */
    static int8_t  bfm_act[2048][BFM_N_MAX];
    static int8_t  bfm_wgt[2048][BFM_N_MAX];
    static int32_t bfm_out[2048][BFM_N_MAX];
    bandwidth_report_t bfm_report;
    memset(&bfm_report, 0, sizeof(bfm_report));

    bfm_reset();
    bfm_configure(&cfg);
    int rc_bfm = bfm_run_tile(bfm_act, bfm_wgt, bfm_out, 2048, &bfm_report);
    if (rc_bfm != 0) {
        fprintf(stderr, "bfm run_tile rc=%d\n", rc_bfm);
        bfm_close();
        return 3;
    }

    /* G4b: bitexact comparison */
    int mismatches = 0;
    uint64_t steps = ref_report.total_compute_cycles;
    if (steps > 2048) steps = 2048;
    for (uint64_t s = 0; s < steps; ++s) {
        for (int k = 0; k < 16; ++k) {
            if (ref_act[s][k] != bfm_act[s][k]) {
                if (mismatches < 5)
                    fprintf(stderr, "MISMATCH act[%lu][%d] ref=%d bfm=%d\n",
                            (unsigned long)s, k, ref_act[s][k], bfm_act[s][k]);
                mismatches++;
            }
            if (ref_wgt[s][k] != bfm_wgt[s][k]) {
                if (mismatches < 5)
                    fprintf(stderr, "MISMATCH wgt[%lu][%d] ref=%d bfm=%d\n",
                            (unsigned long)s, k, ref_wgt[s][k], bfm_wgt[s][k]);
                mismatches++;
            }
        }
    }

    printf("G4b functional correctness: %s (mismatches=%d)\n",
           mismatches == 0 ? "PASS" : "FAIL", mismatches);
    printf("G4b report: refc compute_cycles=%lu  bfm compute_cycles=%lu\n",
           (unsigned long)ref_report.total_compute_cycles,
           (unsigned long)bfm_report.total_compute_cycles);
    printf("G4b skew_overflow=%u skew_underflow=%u bank_conflicts=%u\n",
           bfm_report.skew_fifo_overflow,
           bfm_report.skew_fifo_underflow,
           bfm_report.bank_conflict_events);

    bfm_close();
    return mismatches == 0 ? 0 : 4;
}
