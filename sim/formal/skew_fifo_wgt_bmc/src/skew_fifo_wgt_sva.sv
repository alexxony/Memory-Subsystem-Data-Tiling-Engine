// skew_fifo_wgt_sva.sv — Phase 5 SVA property set for skew_fifo_wgt.
// Mirror of skew_fifo_act_sva. Key difference: wgt has i_drain_req port,
// which is an additional legitimate occupancy-decrease path (via pop_en gating
// + drain_flush_c). P2 antecedent guards both !i_pop_ready AND !i_drain_req.
//
// Properties:
//   P1 Data-hold-when-full : chain full + push + no pop |=> every chain stage $stable
//   P2 Pop-advance gate    : !i_pop_ready && !i_drain_req |-> !pop_en
//                            !i_pop_ready && !i_drain_req |=> occupancy non-decreasing
//   P3 no-overflow         : occupancy[row] <= depth(row)
//   P4 no-underflow        : pop_en |-> occupancy != 0
//   P5 push_ready gate     : o_push_ready[gi] |-> !skid_vld_q[gi] && !i_drain_req

`ifndef SYNTHESIS
module skew_fifo_wgt_sva #(
    parameter int N      = 16,
    parameter int DATA_W = 8
) (
    input logic                            clk,
    input logic                            rst_n,
    input logic [N-1:0]                    i_push_valid,
    input logic [N-1:0]                    i_pop_ready,
    input logic                            i_drain_req,
    input logic [N-1:0]                    o_pop_valid,
    input logic [N-1:0]                    o_push_ready,
    // DUT internals (via bind):
    input logic [N-1:0][N-1:0][DATA_W-1:0] chain_data_q,
    input logic [N-1:0][N-1:0]             chain_vld_q,
    input logic [N-1:0][$clog2(N+1)-1:0]   occupancy_q,
    input logic [N-1:0]                    skid_vld_q,
    input logic [N-1:0]                    pop_en,
    input logic [N-1:0]                    chain_full_c
);

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // Row 0 is passthrough. Properties apply to rows 1..N-1.
  generate
    for (genvar gi = 1; gi < N; gi++) begin : gen_sva_row

      // -------- P3: no overflow --------
      ap_no_overflow_row :
        assert property ( occupancy_q[gi] <= gi[$clog2(N+1)-1:0] )
        else $error("[SVA-WGT][row %0d] OVERFLOW: occupancy %0d > depth %0d",
                    gi, occupancy_q[gi], gi);

      // -------- P4: no underflow --------
      ap_no_underflow_row :
        assert property ( pop_en[gi] |-> (occupancy_q[gi] != '0) )
        else $error("[SVA-WGT][row %0d] UNDERFLOW: pop_en with empty chain", gi);

      // -------- P2: pop-advance gate --------
      // i_drain_req is a second legitimate occupancy-decrease path (drain_flush_c
      // shifts chain toward output, enabling pop). Both must be absent to assert
      // that pop_en is gated and occupancy is non-decreasing.
      ap_pop_gate_immediate :
        assert property ( (!i_pop_ready[gi] && !i_drain_req) |-> !pop_en[gi] )
        else $error("[SVA-WGT][row %0d] POP-GATE: pop_en asserted while pop_ready=0 and drain=0", gi);

      ap_pop_gate_occ_nondecr :
        assert property ( (!i_pop_ready[gi] && !i_drain_req)
                          |=> (occupancy_q[gi] >= $past(occupancy_q[gi])) )
        else $error("[SVA-WGT][row %0d] POP-GATE: occupancy decreased w/o pop_ready or drain", gi);

      // -------- P1: data-hold-when-full --------
      for (genvar st = 0; st < gi; st++) begin : gen_hold_stage
        ap_data_hold_full :
          assert property (
            ( chain_full_c[gi] && i_push_valid[gi] && !pop_en[gi] )
            |=> ( pop_en[gi]
                  || ( $stable(chain_data_q[gi][st]) && $stable(chain_vld_q[gi][st]) ) )
          )
          else $error("[SVA-WGT][row %0d stage %0d] DATA-HOLD violated: chain data clobbered while full (no pop)",
                      gi, st);
      end

      // -------- P5: push_ready semantic --------
      ap_push_ready_gate :
        assert property ( o_push_ready[gi] |-> (!skid_vld_q[gi] && !i_drain_req) )
        else $error("[SVA-WGT][row %0d] PUSH-READY asserted while skid occupied or draining", gi);

      // -------- anti-vacuity covers --------
      cp_full_push_nopop :
        cover property ( chain_full_c[gi] && i_push_valid[gi] && !pop_en[gi] );
      cp_popready_low_tailvalid :
        cover property ( !i_pop_ready[gi] && o_pop_valid[gi] );
      cp_drain_req_active :
        cover property ( i_drain_req && (occupancy_q[gi] != '0) );
      cp_skid_capture :
        cover property ( $rose(skid_vld_q[gi]) );

    end
  endgenerate

  // Row 0 passthrough: push_ready always high.
  ap_row0_passthrough_ready :
    assert property ( o_push_ready[0] )
    else $error("[SVA-WGT][row 0] passthrough push_ready deasserted");

endmodule

bind skew_fifo_wgt skew_fifo_wgt_sva #(.N(N), .DATA_W(DATA_W)) u_sva (
    .clk          (clk),
    .rst_n        (rst_n),
    .i_push_valid (i_push_valid),
    .i_pop_ready  (i_pop_ready),
    .i_drain_req  (i_drain_req),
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
