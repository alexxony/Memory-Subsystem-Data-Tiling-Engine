# Clock Domain Map — Phase 3

- Phase: 3 (Microarchitecture)
- Date: 2026-05-11
- Resolution status: OPEN-2-002 resolved → **single sys_clk domain**

## 1. Decision Summary

The Tiling Engine is implemented in a **single sys_clk domain** at 1.0 GHz on
TSMC 28nm. The APB host clock `i_pclk` is tied to `sys_clk` per OPEN-2-002
resolution (REQ-U-002). No CDC required.

## 2. Domain Inventory

| Domain | Frequency | Source | Reset | Notes |
|--------|-----------|--------|-------|-------|
| `sys_clk` | 1.0 GHz | PLL output (external to this block) | `sys_rst_n` (async assert, sync deassert) | Single root |
| `i_pclk` | 1.0 GHz | Aliased to sys_clk | `i_presetn` (aliased to sys_rst_n) | per REQ-U-002 |

## 3. Per-Block Clock Assignment

| Block | Sub-blocks | Domain | Reset |
|-------|------------|--------|-------|
| `apb_regfile` | apb_fsm, addr_dec, rd_mux, reg_array, shadow_array, commit_ctrl, status_mux | sys_clk | sys_rst_n |
| `tile_ctrl_fsm` | main_fsm, abort_handler, drain_counter, irq_gen | sys_clk | sys_rst_n |
| `agu` | loop_ctrl, base_path, lane_fanout_act/wgt/out, mode_ctrl, out_addr_subagu | sys_clk | sys_rst_n |
| `buffer_toggle` | compute_idx, fill_idx | sys_clk | sys_rst_n |
| `sram_act_bank_group` | bank_array × 16 (paired SP macros), port_mux | sys_clk | gated by i_ce; no functional reset |
| `sram_wgt_bank_group` | (mirror of act) | sys_clk | gated by i_ce |
| `sram_out_bank_group` | bank_array × 16 (32-bit width), port_mux | sys_clk | gated by i_ce |
| `bank_rd_mux_act` | per-lane FF × 16 | sys_clk | sys_rst_n |
| `bank_rd_mux_wgt` | per-lane FF × 16 | sys_clk | sys_rst_n |
| `skew_fifo_act` | row shift chains × 16, drain_ctrl, status_aggr | sys_clk | sys_rst_n |
| `skew_fifo_wgt` | col shift chains × 16, drain_ctrl, status_aggr | sys_clk | sys_rst_n |

## 4. Cross-Domain Interfaces

**None.** All inter-block interfaces are single-domain sys_clk.

## 5. External Boundary Synchronizer Stubs (forward-compat)

If a future SoC integrator requires `i_pclk ≠ sys_clk`, the following
synchronizers are required at the `tiling_engine_top` boundary (NOT implemented
in this Phase 3 design — pre-described for future plug-in):

| Signal | Direction | Sync type | Latency |
|--------|-----------|-----------|---------|
| APB transactions | i_pclk → sys_clk | handshake (req/ack) | +4–6 cycles |
| `o_tile_done, o_tile_busy, o_irq, o_buffer_idx` | sys_clk → i_pclk | 2FF | +2 cycles |
| `i_tile_start, i_tile_abort` | i_pclk → sys_clk | pulse-extend + handshake | +3 cycles |
| Configuration commit | i_pclk → sys_clk | already buffered via shadow→main → tile_start edge sync | +2 cycles |

This forward-compat plan is documented but **not realized** in current Phase 3 design.

## 6. Reset Tree

- Single async-assert / sync-deassert reset `sys_rst_n`
- Sync deassert performed at top boundary (4-flop pipeline)
- Distributed via balanced buffer tree to all leaves
- Reset propagation: ≤4 cycles to all leaf flops (REQ-F-011 ac1)

## 7. SRAM Macro Considerations

SRAM macros do not have functional reset; they retain Xs/values across reset. The
design ensures correctness by:
- Gating `i_ce` of SRAM macros until valid AGU output (after S_CONFIGURE)
- AGU outputs are quiesced for ≥4 cycles after sys_rst_n release before S_CONFIGURE
- bank_rd_mux is reset-clearable, so any X from SRAM read before init is masked
  by the registered `valid` lane

## 8. REQ Traceability

- REQ-F-011 (reset to defined idle within 4 cycles): §6
- REQ-U-002 (OPEN-2-002 single-domain resolution): §1, §2
- REQ-A-009 (APB at sys_clk): §2
