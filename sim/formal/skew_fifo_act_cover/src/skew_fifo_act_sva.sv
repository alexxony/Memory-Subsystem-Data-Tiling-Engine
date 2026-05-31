// skew_fifo_act_sva.sv — Phase 5 V2 formal property set for skew_fifo_act.
// Bind file (IEEE 1800-2012 SVA, verification-only). NOT synthesizable.
//
// Scope (stage=1 SVA env build):
//   P1  Data-hold-when-full : when a row's shift chain is full and an upstream push
//                             arrives without a simultaneous pop, every occupied
//                             chain stage MUST retain its value next cycle (no
//                             overwrite / corruption). Push is absorbed by the skid
//                             slot, chain does not shift.
//   P2  Pop-advance gate    : when i_pop_ready[row]=0 (no pop possible) the
//                             pop-driven chain advance MUST be blocked in the SAME
//                             cycle — pop_en deasserted and occupancy non-decreasing.
//
// Supporting invariants (P3/P4) harden the proof and guard against vacuity:
//   P3  no-overflow         : occupancy[row] <= depth(row)            (uarch §5)
//   P4  no-underflow        : ~(pop fires while chain empty)          (uarch §5)
//
// Helper covers ensure P1/P2 antecedents are actually reachable (anti-vacuity).
//
// Bind target: module skew_fifo_act. Internal hierarchical refs used:
//   chain_vld_q, chain_data_q, occupancy_q, skid_vld_q, pop_en,
//   chain_push_c, chain_accept_c, chain_full_c, drain_flush_c (per gen_row[gi]).

`ifndef SYNTHESIS
module skew_fifo_act_sva #(
    parameter int N      = 16,
    parameter int DATA_W = 8
) (
    input logic                     clk,
    input logic                     rst_n,
    input logic [N-1:0]             i_push_valid,
    input logic [N-1:0]             i_pop_ready,
    input logic                     i_drain_req,
    input logic [N-1:0]             o_push_ready,
    input logic [N-1:0]             o_pop_valid,
    input logic [N-1:0]             o_skew_full
);

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // ----------------------------------------------------------------------
  // Per-row properties. Row 0 is passthrough (no chain) → excluded.
  // L_DEPTH for row gi equals gi (chain length). Tail stage index = gi-1.
  // ----------------------------------------------------------------------
  generate
    for (genvar gi = 1; gi < N; gi++) begin : gen_sva_row

      // ----- shorthands into the bound DUT (gen_row[gi]) -----
      // chain_vld_q[gi][s], chain_data_q[gi][s] : stage s valid/data
      // occupancy_q[gi] : current occupancy
      // pop_en[gi]      : effective pop (= i_pop_ready & o_pop_valid)
      // chain_push_c[gi]: effective push into chain stage 0
      // any shift this cycle = push | pop | drain_flush

      // -------- P3: no overflow (occupancy never exceeds depth) --------
      ap_no_overflow_row :
        assert property ( skew_fifo_act_sva.occupancy_q[gi] <= gi )
        else $error("[SVA][row %0d] OVERFLOW: occupancy %0d > depth %0d",
                    gi, skew_fifo_act_sva.occupancy_q[gi], gi);

      // -------- P4: no underflow (no pop while chain empty) --------
      // pop fires (pop_en) only when tail stage valid (o_pop_valid) → occ>0.
      ap_no_underflow_row :
        assert property ( skew_fifo_act_sva.pop_en[gi]
                          |-> (skew_fifo_act_sva.occupancy_q[gi] != '0) )
        else $error("[SVA][row %0d] UNDERFLOW: pop_en with empty chain", gi);

      // -------- P2: pop-advance gate (timing, same-cycle) --------
      // When downstream cannot accept (i_pop_ready[gi]=0), the pop path must be
      // gated immediately: pop_en must be 0 this very cycle (combinational gate).
      ap_pop_gate_immediate :
        assert property ( !i_pop_ready[gi] |-> !skew_fifo_act_sva.pop_en[gi] )
        else $error("[SVA][row %0d] POP-GATE: pop_en asserted while pop_ready=0", gi);

      // And occupancy must not DECREASE when no pop is possible (pop is the only
      // occupancy-decrement source; with pop_ready=0 occupancy holds or grows).
      ap_pop_gate_occ_nondecr :
        assert property ( !i_pop_ready[gi]
                          |=> (skew_fifo_act_sva.occupancy_q[gi]
                               >= $past(skew_fifo_act_sva.occupancy_q[gi])) )
        else $error("[SVA][row %0d] POP-GATE: occupancy decreased w/o pop_ready", gi);

      // -------- P1: data-hold-when-full --------
      // Antecedent: chain full AND upstream push present AND no pop this cycle.
      //   chain_full_c[gi] == (occupancy==gi)
      //   push present     == i_push_valid[gi]
      //   no pop           == !pop_en[gi]
      // Under this, NO shift occurs (chain_push_c blocked via skid, pop_en=0,
      // drain_flush requires tail-empty so excluded when full). Therefore every
      // chain stage value AND its valid bit must be identical next cycle.
      for (genvar st = 0; st < gi; st++) begin : gen_hold_stage
        ap_data_hold_full :
          assert property (
            ( skew_fifo_act_sva.chain_full_c[gi]
              && i_push_valid[gi]
              && !skew_fifo_act_sva.pop_en[gi] )
            |=> ( $stable(skew_fifo_act_sva.chain_data_q[gi][st])
                  && $stable(skew_fifo_act_sva.chain_vld_q[gi][st]) )
          )
          else $error("[SVA][row %0d stage %0d] DATA-HOLD violated: stage mutated while full+push,no-pop",
                      gi, st);
      end

      // -------- anti-vacuity covers --------
      // Prove the P1 antecedent (full + push + no-pop) is reachable.
      cp_full_push_nopop :
        cover property ( skew_fifo_act_sva.chain_full_c[gi]
                         && i_push_valid[gi]
                         && !skew_fifo_act_sva.pop_en[gi] );
      // Prove the P2 antecedent (pop_ready low while tail valid) is reachable.
      cp_popready_low_tailvalid :
        cover property ( !i_pop_ready[gi] && o_pop_valid[gi] );
      // Prove the skid actually absorbs a push (data-hold mechanism active).
      cp_skid_capture :
        cover property ( $rose(skew_fifo_act_sva.skid_vld_q[gi]) );

    end
  endgenerate

  // ----------------------------------------------------------------------
  // Row 0 passthrough sanity: push_ready always high, no storage.
  // ----------------------------------------------------------------------
  ap_row0_passthrough_ready :
    assert property ( o_push_ready[0] )
    else $error("[SVA][row 0] passthrough push_ready deasserted");

endmodule

// Bind into every instance of skew_fifo_act.
bind skew_fifo_act skew_fifo_act_sva #(.N(N), .DATA_W(DATA_W)) u_sva (
    .clk          (clk),
    .rst_n        (rst_n),
    .i_push_valid (i_push_valid),
    .i_pop_ready  (i_pop_ready),
    .i_drain_req  (i_drain_req),
    .o_push_ready (o_push_ready),
    .o_pop_valid  (o_pop_valid),
    .o_skew_full  (o_skew_full)
);
`endif
