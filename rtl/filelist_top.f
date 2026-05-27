// RTL Source Filelist — tiling_engine_top
// Usage: verilator --lint-only -Wall -f rtl/filelist_top.f
//        make lint / make sim TOP=tiling_engine_top

+incdir+rtl/include

// --- Common wrappers ---
rtl/common/sram_sp.sv
rtl/common/sync_reset.sv

// --- Leaf modules (no sub-module dependencies) ---
rtl/apb_regfile/apb_regfile.sv
rtl/buffer_toggle/buffer_toggle.sv
rtl/bank_rd_mux_act/bank_rd_mux_act.sv
rtl/bank_rd_mux_wgt/bank_rd_mux_wgt.sv

// --- AGU (3-stage pipeline, WS/OS dual-mode) ---
rtl/agu/agu.sv

// --- SRAM bank groups (depend on sram_sp) ---
rtl/sram_act_bank_group/sram_act_bank_group.sv
rtl/sram_wgt_bank_group/sram_wgt_bank_group.sv
rtl/sram_out_bank_group/sram_out_bank_group.sv

// --- Skew FIFOs ---
rtl/skew_fifo_act/skew_fifo_act.sv
rtl/skew_fifo_wgt/skew_fifo_wgt.sv

// --- FSM ---
rtl/tile_ctrl_fsm/tile_ctrl_fsm.sv

// --- Top-level ---
rtl/top/tiling_engine_top.sv
