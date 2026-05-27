/* tiling_engine_bfm.h
 *
 * BFM (Bus Functional Model) for Memory Subsystem Data Tiling Engine.
 *
 * Phase 3 deliverable.
 *
 * Default mode: pure C timing model (LT-style blocking transport) — SystemC
 * is not assumed installed; if available, the same translation unit compiles
 * under SystemC TLM-2.0 via `-DBFM_USE_SYSTEMC`.
 *
 * The BFM produces:
 *   1. Bitexact data sequences matching refc/tiling_engine_ref_run_tile()
 *      capture buffers (verified via consistency_check in bfm_test_main).
 *   2. Per-block I/O logs at bfm/logs/{block}_io.log with timestamped records
 *      for use as Phase 4 unit-test golden references.
 *
 * Logging blocks (1 log file per μArch block per architecture.md §2):
 *   - apb_regfile_io.log
 *   - tile_ctrl_fsm_io.log
 *   - agu_io.log
 *   - sram_act_bank_group_io.log
 *   - sram_wgt_bank_group_io.log
 *   - sram_out_bank_group_io.log
 *   - bank_rd_mux_act_io.log
 *   - bank_rd_mux_wgt_io.log
 *   - skew_fifo_act_io.log
 *   - skew_fifo_wgt_io.log
 *   - buffer_toggle_io.log
 *   - tiling_engine_top_io.log
 */

#ifndef TILING_ENGINE_BFM_H
#define TILING_ENGINE_BFM_H

#include <stdint.h>
#include <stddef.h>
#include "../../refc/tiling_engine_ref.h"  /* shared tile_descriptor_t */

#ifdef __cplusplus
extern "C" {
#endif

#define BFM_N_MAX 32

/* BFM session lifecycle */
int  bfm_init(const char *log_dir);     /* opens per-block log files */
void bfm_reset(void);
int  bfm_configure(const tile_descriptor_t *cfg);
int  bfm_run_tile(int8_t  capture_act_seq[][BFM_N_MAX],
                  int8_t  capture_wgt_seq[][BFM_N_MAX],
                  int32_t capture_out_seq[][BFM_N_MAX],
                  size_t  capture_max_steps,
                  bandwidth_report_t *report);
void bfm_close(void);  /* flushes and closes log files */

/* External-memory backing store (shared with refc).
 * The BFM calls the same ext_mem_* functions exported by refc. */

#ifdef __cplusplus
}
#endif

#endif /* TILING_ENGINE_BFM_H */
