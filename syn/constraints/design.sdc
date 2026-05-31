##############################################################################
# design.sdc — Synopsys Design Constraints for tiling_engine_top
#
# Target  : TSMC 28nm, single sys_clk domain @ 1.0 GHz
# Source  : docs/phase-3-uarch/clock-domain-map.md (single-domain decision,
#           OPEN-2-002 resolved, REQ-U-002 / REQ-A-009)
#           rtl/top/tiling_engine_top.sv (port list)
# Format  : SDC 2.1 (Tcl-compatible)
#
# Design facts driving these constraints:
#   - Single clock domain: clk (1.0 GHz target = 1.000 ns period)
#   - Active-low async-assert / sync-deassert reset: rst_n
#   - No async clock crossings (clock-domain-map.md §4: "None")
#   - AGU pipeline: S0 (comb) -> S1 (FF) -> S2 (FF), all single-cycle
#   - SRAM 1-cycle read latency, compensated by act_ce_d1/wgt_ce_d1 FFs
#   - QW-3 critical path: skew_fifo skid_vld_q -> agu stall (comb) ->
#     agu o_*_addr_valid (masked {N{!stall}}); fully intra-clk, single-cycle
#
# NOTE: No multicycle paths exist. Every register-to-register path in this
#       design is single-cycle (AGU S0->S1 and S1->S2 are each one cycle;
#       SRAM read latency is absorbed by pipeline FFs, not a relaxed path).
#       Therefore set_multicycle_path is intentionally omitted.
# NOTE: No asynchronous clock groups. Single clock domain => no
#       set_clock_groups -asynchronous required (clock-domain-map.md §4).
##############################################################################

##############################################################################
# 1. Clock Definitions
##############################################################################
# REQ-U-002 / clock-domain-map.md §2: sys_clk @ 1.0 GHz.
# Period 1.000 ns => 1 GHz. This is the single root clock for the entire
# design; APB host clock i_pclk is aliased to clk (no separate create_clock).
create_clock -name clk -period 1.000 [get_ports clk]

# Clock uncertainty: model PLL jitter + on-chip clock-tree skew.
#   - setup uncertainty 0.080 ns (jitter + skew margin, tight @ 1 GHz / 28nm)
#   - hold  uncertainty 0.030 ns (skew-only margin)
# Values are conservative pre-CTS estimates; refine post-CTS with set_propagated_clock.
set_clock_uncertainty -setup 0.080 [get_clocks clk]
set_clock_uncertainty -hold  0.030 [get_clocks clk]

# Clock transition (slew) target at clock pins — 28nm technology default.
set_clock_transition 0.050 [get_clocks clk]

##############################################################################
# 2. I/O Timing Constraints
##############################################################################
# Conservative budget relative to clk:
#   input_delay  = 0.300 ns  (30% of 1.0 ns period)
#   output_delay = 0.200 ns  (20% of 1.0 ns period)
# All data/control ports are synchronous to clk. clk and rst_n are excluded
# (clk is the reference; rst_n is constrained as a false path in §3).

# ---- Inputs (i_*) -------------------------------------------------------
# APB slave request channel
set_input_delay -clock clk -max 0.300 [get_ports i_psel]
set_input_delay -clock clk -max 0.300 [get_ports i_penable]
set_input_delay -clock clk -max 0.300 [get_ports i_pwrite]
set_input_delay -clock clk -max 0.300 [get_ports i_paddr*]
set_input_delay -clock clk -max 0.300 [get_ports i_pwdata*]
# Tile lifecycle
set_input_delay -clock clk -max 0.300 [get_ports i_tile_abort]
# Systolic-array (SA) edge handshakes
set_input_delay -clock clk -max 0.300 [get_ports i_sa_act_ready*]
set_input_delay -clock clk -max 0.300 [get_ports i_sa_wgt_ready*]
set_input_delay -clock clk -max 0.300 [get_ports i_sa_out_valid*]
set_input_delay -clock clk -max 0.300 [get_ports i_sa_out_data*]
# SRAM fill interface
set_input_delay -clock clk -max 0.300 [get_ports i_fill_valid]
set_input_delay -clock clk -max 0.300 [get_ports i_fill_target*]
set_input_delay -clock clk -max 0.300 [get_ports i_fill_bank_idx*]
set_input_delay -clock clk -max 0.300 [get_ports i_fill_addr*]
set_input_delay -clock clk -max 0.300 [get_ports i_fill_wdata*]
set_input_delay -clock clk -max 0.300 [get_ports i_fill_we]

# ---- Outputs (o_*) ------------------------------------------------------
# APB slave response channel
set_output_delay -clock clk -max 0.200 [get_ports o_prdata*]
set_output_delay -clock clk -max 0.200 [get_ports o_pready]
# Tile lifecycle / status
set_output_delay -clock clk -max 0.200 [get_ports o_tile_done]
set_output_delay -clock clk -max 0.200 [get_ports o_tile_busy]
set_output_delay -clock clk -max 0.200 [get_ports o_buffer_idx]
set_output_delay -clock clk -max 0.200 [get_ports o_irq]
# SA west edge — activation
set_output_delay -clock clk -max 0.200 [get_ports o_sa_act_valid*]
set_output_delay -clock clk -max 0.200 [get_ports o_sa_act_data*]
# SA north edge — weight
set_output_delay -clock clk -max 0.200 [get_ports o_sa_wgt_valid*]
set_output_delay -clock clk -max 0.200 [get_ports o_sa_wgt_data*]
# SA south edge — accumulator write-back ready
set_output_delay -clock clk -max 0.200 [get_ports o_sa_out_ready*]
# SRAM fill interface response
set_output_delay -clock clk -max 0.200 [get_ports o_fill_ready]
set_output_delay -clock clk -max 0.200 [get_ports o_fill_rdata*]
set_output_delay -clock clk -max 0.200 [get_ports o_fill_done]

##############################################################################
# 3. False Paths
##############################################################################
# rst_n is an async-assert / sync-deassert active-low reset
# (clock-domain-map.md §6: async assert, 4-flop sync deassert at top boundary).
# Justification: the asynchronous ASSERTION edge of rst_n is not a timed path —
# it forces flops to a known state irrespective of clk. The synchronous
# DE-ASSERTION is already retimed by the top-boundary sync_reset 4-flop
# pipeline, so the reset-tree leaf timing is closed inside that synchronizer,
# not from the rst_n input port. Timing the rst_n port directly would create
# meaningless, unconstrainable paths. Hence rst_n is declared a false path.
set_false_path -from [get_ports rst_n]

##############################################################################
# 4. Design Rule / Optimization Constraints
##############################################################################
# Limit fanout to keep buffer-tree depth and net delay bounded at 1 GHz.
set_max_fanout 20 [current_design]

# Cap transition (slew) on all nets — 28nm signal-integrity / timing default.
set_max_transition 0.500 [current_design]

##############################################################################
# End of design.sdc
##############################################################################
