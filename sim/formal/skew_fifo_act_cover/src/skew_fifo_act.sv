// skew_fifo_act.sv — Per-row activation skew FIFO (16 rows × depth = row_idx).
// μArch: docs/phase-3-uarch/skew_fifo_act.md. Iron: REQ-F-005, REQ-F-008, REQ-A-011, REQ-U-004.
// Implementation: shift register chain per row (REQ-U-004). Row 0 = passthrough.
// Elastic stage-0 skid buffer per row: absorbs 1-cycle SRAM read-latency in-flight data.
// o_push_ready provides backpressure; upstream MUST NOT push when ready=0.
//
// Drain-phase fix (2-cycle AGU pipeline flush):
//   When FSM asserts i_drain_req, the AGU S1/S2 pipeline still has 1 in-flight datum.
//   s0_vld_c and skid capture must NOT gate on i_drain_req so that datum is absorbed.
//   drain_flush_c: forces shift of data stranded at inner stages toward output so pop can drain.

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
    output logic [N-1:0]               o_push_ready,
    output logic [N-1:0]               o_pop_valid,
    output logic [N-1:0][DATA_W-1:0]   o_pop_data,
    output logic                       o_skew_empty,
    output logic [N-1:0]               o_skew_full
);

  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0][N-1:0][DATA_W-1:0] chain_data_q;  // [row][stage]; stage 0 = newest
  logic [N-1:0][N-1:0]             chain_vld_q;
  logic [N-1:0][$clog2(N+1)-1:0]  occupancy_q;

  // Elastic stage-0: one skid slot per row captures in-flight SRAM data when chain full.
  logic [N-1:0]             skid_vld_q;
  logic [N-1:0][DATA_W-1:0] skid_data_q;

  logic [N-1:0] pop_en;
  logic [N-1:0] row_empty;

  // Intermediate combinational signals (arrays, row-indexed).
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

  // Row 0 combinational defaults (passthrough, no chain).
  assign chain_full_c[0]   = 1'b0;
  assign chain_accept_c[0] = 1'b1;
  assign s0_vld_c[0]       = 1'b0;
  assign s0_data_c[0]      = '0;
  assign chain_push_c[0]   = 1'b0;

  // Row 0: passthrough — no storage, always ready.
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

      // --- Combinational ---

      // Chain capacity.
      assign chain_full_c[gi]   = (occupancy_q[gi] == L_D);
      // Chain accepts new entry only when tail stage is empty (no valid data to overwrite),
      // or a simultaneous pop drains the tail. Using tail_valid instead of chain_full
      // prevents shift-overwrite: occ<L_DEPTH does NOT guarantee tail is free.
      assign chain_accept_c[gi] = ~chain_vld_q[gi][L_DEPTH-1] | pop_en[gi];
      // Skid slot has priority over new upstream push (preserves FIFO order).
      // NOTE: i_drain_req NOT gated here — AGU pipeline has 1 in-flight datum when
      // drain_req first asserts; blocking it would strand data and prevent skew_empty.
      assign s0_vld_c[gi]       = skid_vld_q[gi] | i_push_valid[gi];
      assign s0_data_c[gi]      = skid_vld_q[gi] ? skid_data_q[gi] : i_push_data[gi];
      // Effective push into shift chain.
      assign chain_push_c[gi]   = s0_vld_c[gi] & chain_accept_c[gi];

      // Backpressure: upstream may not push when skid occupied or draining.
      assign o_push_ready[gi] = ~skid_vld_q[gi] & ~i_drain_req;
      // Full: chain at capacity (skid provides 1 extra absorption slot above this).
      assign o_skew_full[gi]  = chain_full_c[gi];

      // Drain flush: in drain mode, if output stage is empty but inner stages have valid
      // data, force a shift to advance data toward output so SA can pop it.
      // Without this, data stranded at stage 0 (occ>0 but vld[L_DEPTH-1]=0) freezes
      // because pop_en=0 and no new pushes arrive to drive the shift.
      logic drain_flush_c;
      if (L_DEPTH > 1) begin : gen_drain_flush
        assign drain_flush_c = i_drain_req
                               & ~chain_vld_q[gi][L_DEPTH-1]
                               & (|chain_vld_q[gi][L_DEPTH-2:0]);
      end else begin : gen_drain_flush
        assign drain_flush_c = 1'b0;
      end

      // --- Skid buffer FF ---
      // Captures upstream data that arrives while chain is full (1-cycle SRAM latency bubble).
      // NOTE: i_drain_req NOT gated on skid capture — same reason as s0_vld_c above.
      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          skid_vld_q[gi]  <= 1'b0;
          skid_data_q[gi] <= '0;
        end else begin
          if (!skid_vld_q[gi]) begin
            // Upstream pushes but chain cannot accept: capture in skid slot.
            if (i_push_valid[gi] & ~chain_accept_c[gi]) begin
              skid_vld_q[gi]  <= 1'b1;
              skid_data_q[gi] <= i_push_data[gi];
            end
          end else begin
            // Skid occupied: drain into chain as soon as chain has capacity.
            if (chain_accept_c[gi])
              skid_vld_q[gi] <= 1'b0;
          end
        end
      end

      // --- Shift chain FF ---
      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          for (int s = 0; s < N; s++) begin
            chain_data_q[gi][s] <= '0;
            chain_vld_q[gi][s]  <= 1'b0;
          end
          occupancy_q[gi] <= '0;
        end else begin
          if (chain_push_c[gi] | pop_en[gi] | drain_flush_c) begin
            // Shift toward tail.
            for (int s = L_DEPTH-1; s > 0; s--) begin
              chain_data_q[gi][s] <= chain_data_q[gi][s-1];
              chain_vld_q[gi][s]  <= chain_vld_q[gi][s-1];
            end
            if (chain_push_c[gi]) begin
              // Push: stage 0 receives new data.
              chain_data_q[gi][0] <= s0_data_c[gi];
              chain_vld_q[gi][0]  <= 1'b1;
            end else begin
              // Pop-only or drain-flush: stage 0 becomes empty.
              chain_data_q[gi][0] <= '0;
              chain_vld_q[gi][0]  <= 1'b0;
            end
          end
          // Occupancy tracking. drain_flush_c has no net push/pop → no occ change.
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
      // Truly empty: chain drained AND skid slot free.
      assign row_empty[gi]   = (occupancy_q[gi] == '0) & ~skid_vld_q[gi];

    end
  endgenerate

  assign o_skew_empty = &row_empty;

endmodule
