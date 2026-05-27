// skew_fifo_wgt.sv — Per-column weight skew FIFO. Mirror of skew_fifo_act.
// μArch: docs/phase-3-uarch/skew_fifo_wgt.md. Iron: REQ-F-005, REQ-F-008, REQ-A-011, REQ-U-004.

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
    output logic [N-1:0]               o_pop_valid,
    output logic [N-1:0][DATA_W-1:0]   o_pop_data,
    output logic                       o_skew_empty,
    output logic [N-1:0]               o_skew_full
);

  // [0][*] entries unused: row 0 is passthrough (no shift register). By design.
  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0][N-1:0][DATA_W-1:0] chain_data_q;
  logic [N-1:0][N-1:0]             chain_vld_q;
  logic [N-1:0][$clog2(N+1)-1:0]   occupancy_q;
  logic [N-1:0] push_en;
  logic [N-1:0] pop_en;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [N-1:0] row_empty;

  always_comb begin
    for (int i = 0; i < N; i++) begin
      push_en[i] = i_push_valid[i] & ~i_drain_req;
      pop_en[i]  = i_pop_ready[i] & o_pop_valid[i];
    end
  end

  assign o_pop_valid[0] = i_push_valid[0];
  assign o_pop_data[0]  = i_push_data[0];
  assign o_skew_full[0] = 1'b0;
  assign row_empty[0]   = 1'b1;

  genvar gi;
  generate
    for (gi = 1; gi < N; gi = gi + 1) begin : gen_col
      localparam int L_DEPTH = gi;

      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          for (int s = 0; s < N; s++) begin
            chain_data_q[gi][s] <= '0;
            chain_vld_q[gi][s]  <= 1'b0;
          end
          occupancy_q[gi] <= '0;
        end else begin
          if (push_en[gi] && pop_en[gi]) begin
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            chain_data_q[gi][0] <= i_push_data[gi];
            chain_vld_q[gi][0]  <= 1'b1;
          end else if (push_en[gi]) begin
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            chain_data_q[gi][0] <= i_push_data[gi];
            chain_vld_q[gi][0]  <= 1'b1;
            if (occupancy_q[gi] < L_DEPTH[$clog2(N+1)-1:0])
              occupancy_q[gi] <= occupancy_q[gi] + 1'b1;
          end else if (pop_en[gi]) begin
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            chain_data_q[gi][0] <= '0;
            chain_vld_q[gi][0]  <= 1'b0;
            if (occupancy_q[gi] > 0) occupancy_q[gi] <= occupancy_q[gi] - 1'b1;
          end
        end
      end

      assign o_pop_valid[gi] = chain_vld_q[gi][L_DEPTH-1];
      assign o_pop_data[gi]  = chain_data_q[gi][L_DEPTH-1];
      assign o_skew_full[gi] = (occupancy_q[gi] == L_DEPTH[$clog2(N+1)-1:0]);
      assign row_empty[gi]   = (occupancy_q[gi] == '0);
    end
  endgenerate

  assign o_skew_empty = &row_empty;

endmodule
