// skew_fifo_act.sv — Per-row activation skew FIFO (16 rows × depth = row_idx).
// μArch: docs/phase-3-uarch/skew_fifo_act.md. Iron: REQ-F-005, REQ-F-008, REQ-A-011, REQ-U-004.
// Implementation: shift register chain per row (REQ-U-004). Row 0 = passthrough.

module skew_fifo_act #(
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

  // Per-row shift chain: row i has i FFs (row 0 is passthrough).
  // We size chain by maximum N-1 stages; per-row depth captured via per-row valid count.

  // Storage and occupancy per row.
  // chain_data_q[0][*] and chain_vld_q[0][*] unused: row 0 is passthrough (no shift register).
  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0][N-1:0][DATA_W-1:0] chain_data_q;  // [row][stage][bits]; stage 0 = newest
  logic [N-1:0][N-1:0]             chain_vld_q;   // matching valid per stage
  /* verilator lint_on UNUSEDSIGNAL */

  // Per-row internal handshake. push_en gated by drain_req.
  // For row 0: passthrough — no storage, pop_valid follows push_valid.
  // For row i (i>=1): pop = chain_vld_q[i][i-1]; push gate = !drain_req & i_push_valid[i].

  // push_en[0] and pop_en[0] unused: row 0 is passthrough. By design.
  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0] push_en;
  logic [N-1:0] pop_en;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [N-1:0] row_empty;

  always_comb begin
    for (int i = 0; i < N; i++) begin
      push_en[i]   = i_push_valid[i] & ~i_drain_req;
      pop_en[i]    = i_pop_ready[i] & o_pop_valid[i];
    end
  end

  // Row 0 passthrough.
  assign o_pop_valid[0] = i_push_valid[0];
  assign o_pop_data[0]  = i_push_data[0];
  assign o_skew_full[0] = 1'b0;

  // Rows 1..N-1: shift chain of depth i.
  // Stage indexing: stage[0] is newest (push side), stage[i-1] is tail (pop side).
  // Shift advances when pop_en[i] OR push_en[i] (push-shift-in pattern).

  // occupancy_q[0][*] unused: row 0 is passthrough (no occupancy tracking). By design.
  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0][$clog2(N+1)-1:0] occupancy_q;
  /* verilator lint_on UNUSEDSIGNAL */

  genvar gi;
  generate
    for (gi = 1; gi < N; gi = gi + 1) begin : gen_row
      localparam int L_DEPTH = gi;

      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          for (int s = 0; s < N; s++) begin
            chain_data_q[gi][s] <= '0;
            chain_vld_q[gi][s]  <= 1'b0;
          end
          occupancy_q[gi] <= '0;
        end else begin
          // Shift behavior: when push_en[gi] and pop_en[gi] together: shift in newest, shift out tail.
          // When only push_en: shift in newest (occupancy may grow up to L_DEPTH).
          // When only pop_en: shift out tail (occupancy decreases).
          // We unify by shifting whenever push_en | pop_en (shift chain semantics with insert/eject).

          if (push_en[gi] && pop_en[gi]) begin
            // Steady state: shift through.
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            chain_data_q[gi][0] <= i_push_data[gi];
            chain_vld_q[gi][0]  <= 1'b1;
            // occupancy unchanged.
          end else if (push_en[gi]) begin
            // Push only: shift in, no eject (occupancy +1 up to L_DEPTH).
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            chain_data_q[gi][0] <= i_push_data[gi];
            chain_vld_q[gi][0]  <= 1'b1;
            if (occupancy_q[gi] < L_DEPTH[$clog2(N+1)-1:0])
              occupancy_q[gi] <= occupancy_q[gi] + 1'b1;
          end else if (pop_en[gi]) begin
            // Pop only: tail consumed, internal entries shift toward tail, newest becomes invalid.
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
      // Full: occupancy reached depth.
      assign o_skew_full[gi] = (occupancy_q[gi] == L_DEPTH[$clog2(N+1)-1:0]);
      assign row_empty[gi]   = (occupancy_q[gi] == '0);
    end
  endgenerate

  // Row 0 is empty in storage sense (no stages).
  assign row_empty[0] = 1'b1;

  // Aggregate empty: all rows empty.
  assign o_skew_empty = &row_empty;

endmodule
