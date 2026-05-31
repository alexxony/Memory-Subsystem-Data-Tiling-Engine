// skew_fifo_act_sva.sv — Phase 5 V2 formal/assertion property set for skew_fifo_act.
// Bind file (IEEE 1800-2012 SVA, verification-only). NOT synthesizable.
//
// Engine note: the installed oss-cad-suite yosys is built WITHOUT Verific; its native
// frontend silently drops assert/cover (0 cells) so SymbiYosys would PASS vacuously.
// This property set is therefore checked with Verilator concurrent-assertion simulation
// (verilator --assert), driven by sim/formal/tb_skew_fifo_act_sva.sv.
//
// DUT internals (chain_*, occupancy_q, skid_vld_q, pop_en, chain_full_c) are brought
// in as bind PORTS — bind connects them against the parent (skew_fifo_act) scope,
// including non-port internal signals. This avoids cross-module hierarchical-name
// resolution issues in Verilator.
//
// Properties:
//   P1 Data-hold-when-full : chain full + push + no pop  |=> every chain stage $stable
//   P2 Pop-advance gate     : !i_pop_ready |-> !pop_en (same cycle)
//                             !i_pop_ready |=> occupancy non-decreasing
//   P3 no-overflow          : occupancy[row] <= depth(row)
//   P4 no-underflow         : pop_en |-> occupancy != 0

`ifndef SYNTHESIS
module skew_fifo_act_sva #(
    parameter int N      = 16,
    parameter int DATA_W = 8
) (
    input logic                       clk,
    input logic                       rst_n,
    input logic [N-1:0]               i_push_valid,
    input logic [N-1:0]               i_pop_ready,
    input logic [N-1:0]               o_pop_valid,
    input logic [N-1:0]               o_push_ready,
    // DUT internals (connected by bind against parent scope):
    input logic [N-1:0][N-1:0][DATA_W-1:0] chain_data_q,
    input logic [N-1:0][N-1:0]             chain_vld_q,
    input logic [N-1:0][$clog2(N+1)-1:0]   occupancy_q,
    input logic [N-1:0]                    skid_vld_q,
    input logic [N-1:0]                    pop_en,
    input logic [N-1:0]                    chain_full_c
);

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // Row 0 is passthrough (no chain). Properties apply to rows 1..N-1.
  // depth(row) == row; tail stage index == row-1.
  generate
    for (genvar gi = 1; gi < N; gi++) begin : gen_sva_row

      // -------- P3: no overflow --------
      ap_no_overflow_row :
        assert property ( occupancy_q[gi] <= gi[$clog2(N+1)-1:0] )
        else $error("[SVA][row %0d] OVERFLOW: occupancy %0d > depth %0d",
                    gi, occupancy_q[gi], gi);

      // -------- P4: no underflow (pop only when chain non-empty) --------
      ap_no_underflow_row :
        assert property ( pop_en[gi] |-> (occupancy_q[gi] != '0) )
        else $error("[SVA][row %0d] UNDERFLOW: pop_en with empty chain", gi);

      // -------- P2: pop-advance gate (same-cycle combinational gate) --------
      ap_pop_gate_immediate :
        assert property ( !i_pop_ready[gi] |-> !pop_en[gi] )
        else $error("[SVA][row %0d] POP-GATE: pop_en asserted while pop_ready=0", gi);

      // occupancy must not decrease when no pop possible (pop is sole decrement source)
      ap_pop_gate_occ_nondecr :
        assert property ( !i_pop_ready[gi] |=> (occupancy_q[gi] >= $past(occupancy_q[gi])) )
        else $error("[SVA][row %0d] POP-GATE: occupancy decreased w/o pop_ready", gi);

      // -------- P1: data-hold-when-full --------
      // Spec: when chain full and a push arrives, existing valid stage data must NOT
      // be overwritten/corrupted — it HOLDS, unless a pop simultaneously drains it.
      //
      // Precise form: if (full AND push AND no-pop) at cycle T, then at T+1 every chain
      // stage is $stable — PROVIDED no pop fires at T+1 (a legitimate pop at T+1 may
      // drain/shift the chain; the spec explicitly exempts simultaneous pop). The
      // "no pop at T+1" guard is expressed by gating the consequent on !pop_en.
      // This is the data-integrity (no-overwrite) guarantee: the push is absorbed by
      // the skid slot and must never clobber resident chain data.
      for (genvar st = 0; st < gi; st++) begin : gen_hold_stage
        ap_data_hold_full :
          assert property (
            ( chain_full_c[gi] && i_push_valid[gi] && !pop_en[gi] )
            |=> ( pop_en[gi]   // pop at T+1 legitimately drains → hold not required
                  || ( $stable(chain_data_q[gi][st]) && $stable(chain_vld_q[gi][st]) ) )
          )
          else $error("[SVA][row %0d stage %0d] DATA-HOLD violated: resident data clobbered by push while full (no pop)",
                      gi, st);
      end

      // -------- anti-vacuity covers (mirrored in TB counters too) --------
      cp_full_push_nopop :
        cover property ( chain_full_c[gi] && i_push_valid[gi] && !pop_en[gi] );
      cp_popready_low_tailvalid :
        cover property ( !i_pop_ready[gi] && o_pop_valid[gi] );
      cp_skid_capture :
        cover property ( $rose(skid_vld_q[gi]) );

    end
  endgenerate

  // Row 0 passthrough: push_ready always high.
  ap_row0_passthrough_ready :
    assert property ( o_push_ready[0] )
    else $error("[SVA][row 0] passthrough push_ready deasserted");

endmodule

// Bind into every skew_fifo_act instance. Internal signals resolve against parent scope.
bind skew_fifo_act skew_fifo_act_sva #(.N(N), .DATA_W(DATA_W)) u_sva (
    .clk          (clk),
    .rst_n        (rst_n),
    .i_push_valid (i_push_valid),
    .i_pop_ready  (i_pop_ready),
    .o_pop_valid  (o_pop_valid),
    .o_push_ready (o_push_ready),
    .chain_data_q (chain_data_q),
    .chain_vld_q  (chain_vld_q),
    .occupancy_q  (occupancy_q),
    .skid_vld_q   (skid_vld_q),
    .pop_en       (pop_en),
    .chain_full_c (chain_full_c)
);
`endif
