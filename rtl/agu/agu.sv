// agu.sv — Address Generation Unit (3-stage pipeline, WS/OS, 16 lanes).
// μArch: docs/phase-3-uarch/agu.md. Iron: REQ-F-003, REQ-F-004, REQ-A-005, REQ-P-001, REQ-P-003, REQ-U-003.
// Pipeline:
//   S0: counter cascade + stride multiplier (4-axis: M, N, K, batch)
//   S1: 5-input adder tree (base + 4 products) → registered scalar_base_addr
//   S2: per-lane adder (scalar_base + k * lane_stride) → registered output FF
//
// Mode encoding:
//   2'b00: WS — loop order batch → K → M → N (innermost N)
//   2'b01: OS — loop order batch → M → N → K (innermost K)

module agu #(
    parameter int N         = 16,
    parameter int ADDR_W    = 16,
    parameter int STRIDE_W  = 32,
    parameter int BOUND_W   = 12,
    parameter int MODE_W    = 2
) (
    input  logic                       clk,
    input  logic                       rst_n,
    input  logic                       i_tile_start,
    input  logic [MODE_W-1:0]          i_mode_select,
    input  logic [BOUND_W-1:0]         i_tile_bound_M,
    input  logic [BOUND_W-1:0]         i_tile_bound_N,
    input  logic [BOUND_W-1:0]         i_tile_bound_K,
    input  logic [BOUND_W-1:0]         i_tile_bound_batch,
    input  logic [STRIDE_W-1:0]        i_act_base,
    input  logic [STRIDE_W-1:0]        i_wgt_base,
    input  logic [STRIDE_W-1:0]        i_out_base,
    input  logic [STRIDE_W-1:0]        i_act_stride_M,
    input  logic [STRIDE_W-1:0]        i_act_stride_K,
    input  logic [STRIDE_W-1:0]        i_act_stride_batch,
    input  logic [STRIDE_W-1:0]        i_wgt_stride_K,
    input  logic [STRIDE_W-1:0]        i_wgt_stride_N,
    input  logic [STRIDE_W-1:0]        i_wgt_stride_batch,
    input  logic [STRIDE_W-1:0]        i_out_stride_M,
    input  logic [STRIDE_W-1:0]        i_out_stride_N,
    input  logic [STRIDE_W-1:0]        i_out_stride_batch,
    input  logic [N-1:0]               i_skew_act_full,
    input  logic [N-1:0]               i_skew_wgt_full,
    input  logic                       i_drain_active,
    output logic [N-1:0][ADDR_W-1:0]   o_act_addr,
    output logic [N-1:0][ADDR_W-1:0]   o_wgt_addr,
    output logic [N-1:0][ADDR_W-1:0]   o_out_addr,
    output logic [N-1:0]               o_act_addr_valid,
    output logic [N-1:0]               o_wgt_addr_valid,
    output logic [N-1:0]               o_out_addr_valid,
    output logic                       o_last_addr_pulse,
    output logic                       o_agu_busy
);

  // -------------------------------------------------------------
  // 2-state local FSM (AGU_IDLE / AGU_EMIT)
  // -------------------------------------------------------------
  logic agu_active_q;

  // Backpressure: only active lanes participate in stall.
  // act lanes: k * act_stride_M → M-row fan-out → mask [0..tile_bound_M-1]
  // wgt lanes: k * wgt_stride_N → N-col fan-out → mask [0..tile_bound_N-1]
  logic [N-1:0] act_lane_mask, wgt_lane_mask;
  always_comb begin
    for (int i = 0; i < N; i++) begin
      act_lane_mask[i] = (BOUND_W'(unsigned'(i)) < i_tile_bound_M);
      wgt_lane_mask[i] = (BOUND_W'(unsigned'(i)) < i_tile_bound_N);
    end
  end
  logic stall;
  assign stall = (|(i_skew_act_full & act_lane_mask)) | (|(i_skew_wgt_full & wgt_lane_mask));


  // -------------------------------------------------------------
  // Loop counters: l_M, l_N, l_K, l_batch (12-bit)
  // -------------------------------------------------------------
  logic [BOUND_W-1:0] l_M_q,     l_N_q,     l_K_q,     l_batch_q;
  logic [BOUND_W-1:0] l_M_d,     l_N_d,     l_K_d,     l_batch_d;
  logic               last_addr_pulse_q;
  logic [MODE_W-1:0]  mode_q;

  // Mode-aware inner loop selection.
  // WS=0: inner-to-outer = N, M, K, batch  →  carry: N overflow ⇒ M++; M overflow ⇒ K++; K overflow ⇒ batch++
  // OS=1: inner-to-outer = K, N, M, batch  →  carry: K overflow ⇒ N++; N overflow ⇒ M++; M overflow ⇒ batch++

  logic at_last_N, at_last_M, at_last_K, at_last_B;
  assign at_last_N = (l_N_q     == (i_tile_bound_N     - 1'b1));
  assign at_last_M = (l_M_q     == (i_tile_bound_M     - 1'b1));
  assign at_last_K = (l_K_q     == (i_tile_bound_K     - 1'b1));
  assign at_last_B = (l_batch_q == (i_tile_bound_batch - 1'b1));

  // last-address detection: innermost overflows with all outer at terminal.
  logic last_now;

  always_comb begin
    l_M_d     = l_M_q;
    l_N_d     = l_N_q;
    l_K_d     = l_K_q;
    l_batch_d = l_batch_q;
    last_now  = 1'b0;

    if (agu_active_q && !stall) begin
      unique case (mode_q)
        2'b00: begin  // WS: inner=N
          if (at_last_N) begin
            l_N_d = '0;
            if (at_last_M) begin
              l_M_d = '0;
              if (at_last_K) begin
                l_K_d = '0;
                if (at_last_B) begin
                  l_batch_d = '0;
                  last_now  = 1'b1;
                end else begin
                  l_batch_d = l_batch_q + 1'b1;
                end
              end else begin
                l_K_d = l_K_q + 1'b1;
              end
            end else begin
              l_M_d = l_M_q + 1'b1;
            end
          end else begin
            l_N_d = l_N_q + 1'b1;
          end
        end
        2'b01: begin  // OS: inner=K
          if (at_last_K) begin
            l_K_d = '0;
            if (at_last_N) begin
              l_N_d = '0;
              if (at_last_M) begin
                l_M_d = '0;
                if (at_last_B) begin
                  l_batch_d = '0;
                  last_now  = 1'b1;
                end else begin
                  l_batch_d = l_batch_q + 1'b1;
                end
              end else begin
                l_M_d = l_M_q + 1'b1;
              end
            end else begin
              l_N_d = l_N_q + 1'b1;
            end
          end else begin
            l_K_d = l_K_q + 1'b1;
          end
        end
        default: ;  // reserved modes: counters hold
      endcase
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      agu_active_q      <= 1'b0;
      l_M_q             <= '0;
      l_N_q             <= '0;
      l_K_q             <= '0;
      l_batch_q         <= '0;
      last_addr_pulse_q <= 1'b0;
      mode_q            <= '0;
    end else begin
      last_addr_pulse_q <= 1'b0;
      $display("[AGU_DEBUG] cycle=%0d, active=%b, stall=%b, act_full=%0h, wgt_full=%0h, M=%0d, N=%0d, K=%0d, B=%0d, last_now=%b",
               $time, agu_active_q, stall, i_skew_act_full, i_skew_wgt_full,
               l_M_q, l_N_q, l_K_q, l_batch_q, last_now);
      if (i_tile_start) begin
        agu_active_q <= 1'b1;
        mode_q       <= i_mode_select;
        l_M_q        <= '0;
        l_N_q        <= '0;
        l_K_q        <= '0;
        l_batch_q    <= '0;
      end else if (agu_active_q && last_now && !stall) begin
        agu_active_q      <= 1'b0;
        last_addr_pulse_q <= 1'b1;
      end else begin
        l_M_q     <= l_M_d;
        l_N_q     <= l_N_d;
        l_K_q     <= l_K_d;
        l_batch_q <= l_batch_d;
      end
    end
  end

  assign o_agu_busy        = agu_active_q;
  assign o_last_addr_pulse = last_addr_pulse_q;

  // -------------------------------------------------------------
  // S0 (combinational): l_i × stride_i products (4 per buffer)
  // -------------------------------------------------------------
  // For each buffer (act/wgt/out): compute 4 products to be summed in S1.
  // Truncate l_i × stride to STRIDE_W bits.
  logic [STRIDE_W-1:0] act_p_M,     act_p_K,     act_p_batch;
  logic [STRIDE_W-1:0] wgt_p_K,     wgt_p_N,     wgt_p_batch;
  logic [STRIDE_W-1:0] out_p_M,     out_p_N,     out_p_batch;

  always_comb begin
    act_p_M     = STRIDE_W'(l_M_q     * i_act_stride_M);
    act_p_K     = STRIDE_W'(l_K_q     * i_act_stride_K);
    act_p_batch = STRIDE_W'(l_batch_q * i_act_stride_batch);

    wgt_p_K     = STRIDE_W'(l_K_q     * i_wgt_stride_K);
    wgt_p_N     = STRIDE_W'(l_N_q     * i_wgt_stride_N);
    wgt_p_batch = STRIDE_W'(l_batch_q * i_wgt_stride_batch);

    out_p_M     = STRIDE_W'(l_M_q     * i_out_stride_M);
    out_p_N     = STRIDE_W'(l_N_q     * i_out_stride_N);
    out_p_batch = STRIDE_W'(l_batch_q * i_out_stride_batch);
  end

  // -------------------------------------------------------------
  // S0 pipeline registers (latching products + active + valid + WS-weight-gate)
  // -------------------------------------------------------------
  logic                s1_active_q;
  logic [STRIDE_W-1:0] s1_act_base_q;
  logic [STRIDE_W-1:0] s1_wgt_base_q;
  logic [STRIDE_W-1:0] s1_out_base_q;
  logic                s1_wgt_gate_q;   // WS: only valid when l_M==0 && l_N==0
  logic                s1_out_gate_q;   // out emission policy (drain-only; here we tie 1'b0 for compute)

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_active_q   <= 1'b0;
      s1_act_base_q <= '0;
      s1_wgt_base_q <= '0;
      s1_out_base_q <= '0;
      s1_wgt_gate_q <= 1'b0;
      s1_out_gate_q <= 1'b0;
    end else if (!stall) begin
      s1_active_q   <= agu_active_q;
      s1_act_base_q <= i_act_base + act_p_M + act_p_K + act_p_batch;
      s1_wgt_base_q <= i_wgt_base + wgt_p_K + wgt_p_N + wgt_p_batch;
      s1_out_base_q <= i_out_base + out_p_M + out_p_N + out_p_batch;
      // WS weight gating: emit weights only when l_M==0 && l_N==0 (mode 0)
      s1_wgt_gate_q <= (mode_q == 2'b00) ? ((l_M_q == '0) && (l_N_q == '0)) : 1'b1;
      // Output gating: by spec §9.3, output address emission occurs during S_DRAIN
      // (WS: per (M,N) commit; OS: drain phase write-back).
      s1_out_gate_q <= i_drain_active;
    end
  end

  // -------------------------------------------------------------
  // S2: per-lane offset add. lane_offset_act[k] = k * act_stride_M.
  //     lane_offset_wgt[k] = k * wgt_stride_N.
  //     lane_offset_out[k] = k * out_stride_N.
  // -------------------------------------------------------------
  logic [N-1:0][ADDR_W-1:0] act_addr_q;
  logic [N-1:0][ADDR_W-1:0] wgt_addr_q;
  logic [N-1:0][ADDR_W-1:0] out_addr_q;
  logic [N-1:0]             act_valid_q;
  logic [N-1:0]             wgt_valid_q;
  logic [N-1:0]             out_valid_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      act_addr_q  <= '0;
      wgt_addr_q  <= '0;
      out_addr_q  <= '0;
      act_valid_q <= '0;
      wgt_valid_q <= '0;
      out_valid_q <= '0;
    end else if (!stall) begin
      for (int k = 0; k < N; k++) begin
        act_addr_q[k]  <= ADDR_W'(s1_act_base_q + (STRIDE_W'(k) * i_act_stride_M));
        wgt_addr_q[k]  <= ADDR_W'(s1_wgt_base_q + (STRIDE_W'(k) * i_wgt_stride_N));
        out_addr_q[k]  <= ADDR_W'(s1_out_base_q + (STRIDE_W'(k) * i_out_stride_N));
        act_valid_q[k] <= s1_active_q & act_lane_mask[k];
        wgt_valid_q[k] <= s1_active_q & s1_wgt_gate_q & wgt_lane_mask[k];
        out_valid_q[k] <= s1_active_q & s1_out_gate_q & wgt_lane_mask[k];
      end
    end
  end

  assign o_act_addr        = act_addr_q;
  assign o_wgt_addr        = wgt_addr_q;
  assign o_out_addr        = out_addr_q;
  assign o_act_addr_valid  = act_valid_q & {N{!stall}};
  assign o_wgt_addr_valid  = wgt_valid_q & {N{!stall}};
  assign o_out_addr_valid  = out_valid_q & {N{!stall}};

endmodule
