# μArch Spec — `tiling_engine_top`

- Upstream: architecture.md §3.11
- Iron: all REQ-F-* and REQ-A-* via instantiated children

## 1. Purpose

Top-level wrapper. Instantiates all 11 blocks (sram_act/wgt/out_bank_group ×3,
agu, apb_regfile, tile_ctrl_fsm, skew_fifo_act/wgt ×2, bank_rd_mux_act/wgt ×2,
buffer_toggle), binds parameters, exposes external boundary per io_definition.json + sram_fill_interface (ADR-001).

## 2. Hierarchy

```d2
direction: down

tiling_engine_top: "tiling_engine_top" {
  u_apb_regfile: "u_apb_regfile" {shape: rectangle}
  u_tile_ctrl_fsm: "u_tile_ctrl_fsm" {shape: rectangle}
  u_buffer_toggle: "u_buffer_toggle" {shape: rectangle}
  u_agu: "u_agu" {shape: rectangle}

  u_sram_act_bank_group: "u_sram_act_bank_group" {shape: cylinder}
  u_sram_wgt_bank_group: "u_sram_wgt_bank_group" {shape: cylinder}
  u_sram_out_bank_group: "u_sram_out_bank_group" {shape: cylinder}

  u_bank_rd_mux_act: "u_bank_rd_mux_act" {shape: rectangle}
  u_bank_rd_mux_wgt: "u_bank_rd_mux_wgt" {shape: rectangle}

  u_skew_fifo_act: "u_skew_fifo_act" {shape: rectangle}
  u_skew_fifo_wgt: "u_skew_fifo_wgt" {shape: rectangle}
}
```

## 3. External Boundary

Per architecture.md §3.11. Includes:
- Clock/reset: `sys_clk, sys_rst_n` (plus `i_pclk == sys_clk`, `i_presetn == sys_rst_n` per OPEN-2-002 resolution)
- APB: `i_psel, i_penable, i_pwrite, i_paddr[11:0], i_pwdata[31:0], o_prdata[31:0], o_pready`
- Tile lifecycle: `i_tile_start, i_tile_abort, o_tile_done, o_tile_busy, o_buffer_idx, o_irq`
- SA edges: per io_definition.json (act_edge, wgt_edge, out_edge)
- SRAM fill interface (replaces AXI per OPEN-1-006 / ADR-001):
  - `i_fill_valid, o_fill_ready, i_fill_target[1:0], i_fill_bank_idx[3:0], i_fill_addr[15:0], i_fill_wdata[31:0], i_fill_we, o_fill_rdata[31:0], o_fill_done`

## 4. Clock & Reset Tree

Single sys_clk domain throughout (per OPEN-2-002 resolution).

Reset tree:
- `sys_rst_n` async-assert / sync-deassert sync at top boundary
- Distributed to all child blocks via balanced reset buffer tree (Phase 4 physical concern)

No CDC required.

## 5. Parameters

| Parameter | Default | Used by |
|-----------|---------|---------|
| N | 16 | all banked/lane blocks |
| DATA_W | 8 | sram_act/wgt, skew_fifo, bank_rd_mux |
| ACC_W | 32 | sram_out, output port |
| ADDR_W | 16 | agu, sram banks |
| STRIDE_W | 32 | agu |
| BOUND_W | 12 | agu, apb_regfile.TILE_M/N/K |

## 6. Storage Total

| Source | Bits |
|--------|------|
| apb_regfile (FF) | ~1.4 kb |
| tile_ctrl_fsm (FF) | ~14 b |
| agu (FF) | ~800 |
| buffer_toggle (FF) | 2 |
| skew_fifo_act/wgt (FF) | 2 × ~976 = ~1.95 kb |
| bank_rd_mux_act/wgt (FF) | 2 × 144 = 288 b |
| sram_act_bank_group | 16 MiB (SRAM) |
| sram_wgt_bank_group | 16 MiB (SRAM) |
| sram_out_bank_group | 64 MiB (SRAM) |

Note: SRAM totals = 16 banks × 2 halves × (64 KiB × 8 b = 64 KiB per macro for act/wgt) = 2 MiB per group; 8 MiB for output (×32 b). Earlier table in architecture.md §6 has SRAM total 12 MiB — consistent with these per-group numbers.

## 7. REQ Traceability

All REQs satisfied via children. See req-uarch-traceability.md for full mapping.
