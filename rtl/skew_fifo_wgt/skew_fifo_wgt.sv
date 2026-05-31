// skew_fifo_wgt.sv — Per-column weight skew FIFO. Mirror of skew_fifo_act.
// μArch: docs/phase-3-uarch/skew_fifo_wgt.md. Iron: REQ-F-005, REQ-F-008, REQ-A-011, REQ-U-004.
// Elastic stage-0 skid buffer per row: absorbs 1-cycle SRAM read-latency in-flight data.
// o_push_ready provides backpressure; upstream MUST NOT push when ready=0.
//
// Drain-phase fix: same as skew_fifo_act — see that file for detailed rationale.

module skew_fifo_wgt #(
    parameter int N      = 16,
    parameter int DATA_W = 8
) (
    input  logic                       clk,
    input  logic                       rst_n,
    input  logic [N-1:0]               i_push_valid,
    input  logic [N-1:0][DATA_W-1:0]   i_push_data,
    input  logic [N-1:0]               i_pop_ready,
    input  logic                       i_drain_req,
    output logic [N-1:0]               o_push_ready,
    output logic [N-1:0]               o_pop_valid,
    output logic [N-1:0][DATA_W-1:0]   o_pop_data,
    output logic                       o_skew_empty,
    output logic [N-1:0]               o_skew_full
);

  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0][N-1:0][DATA_W-1:0] chain_data_q;
  logic [N-1:0][N-1:0]             chain_vld_q;
  logic [N-1:0][$clog2(N+1)-1:0]  occupancy_q;

  logic [N-1:0]             skid_vld_q;
  logic [N-1:0][DATA_W-1:0] skid_data_q;

  logic [N-1:0] pop_en;
  logic [N-1:0] row_empty;

  logic [N-1:0]             chain_full_c;
  logic [N-1:0]             chain_accept_c;
  logic [N-1:0]             s0_vld_c;
  logic [N-1:0][DATA_W-1:0] s0_data_c;
  logic [N-1:0]             chain_push_c;
  /* verilator lint_on UNUSEDSIGNAL */

  always_comb begin
    for (int i = 0; i < N; i++)
      pop_en[i] = i_pop_ready[i] & o_pop_valid[i];
  end

  assign chain_full_c[0]   = 1'b0;
  assign chain_accept_c[0] = 1'b1;
  assign s0_vld_c[0]       = 1'b0;
  assign s0_data_c[0]      = '0;
  assign chain_push_c[0]   = 1'b0;

  assign o_push_ready[0] = 1'b1;
  assign o_pop_valid[0]  = i_push_valid[0];
  assign o_pop_data[0]   = i_push_data[0];
  assign o_skew_full[0]  = 1'b0;
  assign row_empty[0]    = 1'b1;

  genvar gi;
  generate
    for (gi = 1; gi < N; gi = gi + 1) begin : gen_row
      localparam int                    L_DEPTH = gi;
      localparam logic [$clog2(N+1)-1:0] L_D    = ($clog2(N+1))'(gi);

      assign chain_full_c[gi]   = (occupancy_q[gi] == L_D);
      // Tail-valid guard: accept new push only when tail stage is empty or simultaneous pop
      // frees it. Prevents shift-overwrite when occ<L_DEPTH but tail already holds valid data.
      assign chain_accept_c[gi] = ~chain_vld_q[gi][L_DEPTH-1] | pop_en[gi];
      assign s0_vld_c[gi]       = skid_vld_q[gi] | i_push_valid[gi];
      assign s0_data_c[gi]      = skid_vld_q[gi] ? skid_data_q[gi] : i_push_data[gi];
      assign chain_push_c[gi]   = s0_vld_c[gi] & chain_accept_c[gi];

      assign o_push_ready[gi] = ~skid_vld_q[gi] & ~i_drain_req;
      assign o_skew_full[gi]  = chain_full_c[gi];

      logic drain_flush_c;
      if (L_DEPTH > 1) begin : gen_drain_flush
        assign drain_flush_c = i_drain_req
                               & ~chain_vld_q[gi][L_DEPTH-1]
                               & (|chain_vld_q[gi][L_DEPTH-2:0]);
      end else begin : gen_drain_flush
        assign drain_flush_c = 1'b0;
      end

      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          skid_vld_q[gi]  <= 1'b0;
          skid_data_q[gi] <= '0;
        end else begin
          if (!skid_vld_q[gi]) begin
            if (i_push_valid[gi] & ~chain_accept_c[gi]) begin
              skid_vld_q[gi]  <= 1'b1;
              skid_data_q[gi] <= i_push_data[gi];
            end
          end else begin
            if (chain_accept_c[gi])
              skid_vld_q[gi] <= 1'b0;
          end
        end
      end

      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          for (int s = 0; s < N; s++) begin
            chain_data_q[gi][s] <= '0;
            chain_vld_q[gi][s]  <= 1'b0;
          end
          occupancy_q[gi] <= '0;
        end else begin
          if (chain_push_c[gi] | pop_en[gi] | drain_flush_c) begin
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            if (chain_push_c[gi]) begin
              chain_data_q[gi][0] <= s0_data_c[gi];
              chain_vld_q[gi][0]  <= 1'b1;
            end else begin
              chain_data_q[gi][0] <= '0;
              chain_vld_q[gi][0]  <= 1'b0;
            end
          end
          if (chain_push_c[gi] & ~pop_en[gi]) begin
            if (occupancy_q[gi] < L_D)
              occupancy_q[gi] <= occupancy_q[gi] + 1'b1;
          end else if (~chain_push_c[gi] & pop_en[gi]) begin
            if (occupancy_q[gi] > '0)
              occupancy_q[gi] <= occupancy_q[gi] - 1'b1;
          end
        end
      end

      assign o_pop_valid[gi] = chain_vld_q[gi][L_DEPTH-1];
      assign o_pop_data[gi]  = chain_data_q[gi][L_DEPTH-1];
      assign row_empty[gi]   = (occupancy_q[gi] == '0) & ~skid_vld_q[gi];
    end
  endgenerate

  assign o_skew_empty = &row_empty;

endmodule
