// tiling_engine_top.sv — Top-level integration: 11 sub-blocks, single sys_clk domain.
// μArch: docs/phase-3-uarch/tiling_engine_top.md.
// Iron: all REQ-F-* and REQ-A-* satisfied via children.

module tiling_engine_top #(
    parameter int N        = 16,
    parameter int DATA_W   = 8,
    parameter int ACC_W    = 32,
    parameter int ADDR_W   = 16,
    parameter int STRIDE_W = 32,
    parameter int BOUND_W  = 12
) (
    input  logic                     clk,
    input  logic                     rst_n,

    // APB slave interface
    input  logic                     i_psel,
    input  logic                     i_penable,
    input  logic                     i_pwrite,
    input  logic [11:0]              i_paddr,
    input  logic [31:0]              i_pwdata,
    output logic [31:0]              o_prdata,
    output logic                     o_pready,

    // Tile lifecycle
    input  logic                     i_tile_abort,
    output logic                     o_tile_done,
    output logic                     o_tile_busy,
    output logic                     o_buffer_idx,
    output logic                     o_irq,

    // SA west edge — activation (16 rows × DATA_W)
    input  logic [N-1:0]             i_sa_act_ready,
    output logic [N-1:0]             o_sa_act_valid,
    output logic [N-1:0][DATA_W-1:0] o_sa_act_data,

    // SA north edge — weight (16 cols × DATA_W)
    input  logic [N-1:0]             i_sa_wgt_ready,
    output logic [N-1:0]             o_sa_wgt_valid,
    output logic [N-1:0][DATA_W-1:0] o_sa_wgt_data,

    // SA south edge — accumulator write-back (16 cols × ACC_W)
    input  logic [N-1:0]             i_sa_out_valid,
    input  logic [N-1:0][ACC_W-1:0]  i_sa_out_data,
    output logic [N-1:0]             o_sa_out_ready,

    // SRAM fill interface (ADR-001): one bank per cycle
    // i_fill_target: 0=ACT, 1=WGT, 2=OUT(read-only path)
    input  logic                     i_fill_valid,
    output logic                     o_fill_ready,
    input  logic [1:0]               i_fill_target,
    input  logic [3:0]               i_fill_bank_idx,
    input  logic [ADDR_W-1:0]        i_fill_addr,
    /* verilator lint_off UNUSEDSIGNAL */
    input  logic [31:0]              i_fill_wdata,   // [31:8] unused: ACT/WGT SRAM is 8b; upper bits ignored by design
    /* verilator lint_on UNUSEDSIGNAL */
    input  logic                     i_fill_we,
    output logic [31:0]              o_fill_rdata,
    output logic                     o_fill_done
);

  // ---------------------------------------------------------------
  // Internal signals — apb_regfile outputs
  // ---------------------------------------------------------------
  logic        ctrl_enable;
  logic        ctrl_tile_start;
  logic        ctrl_irq_en;
  logic [1:0]  mode_dataflow;
  logic [BOUND_W-1:0]  tile_M, tile_N, tile_K, tile_batch;
  logic [STRIDE_W-1:0] act_base, act_stride_m, act_stride_k, act_stride_batch;
  logic [STRIDE_W-1:0] wgt_base, wgt_stride_k, wgt_stride_n, wgt_stride_batch;
  logic [STRIDE_W-1:0] out_base, out_stride_m, out_stride_n, out_stride_batch;

  // tile_ctrl_fsm outputs
  logic        fsm_agu_tile_start;
  logic [1:0]  fsm_agu_mode;
  logic        fsm_skew_drain_req;
  logic        fsm_buffer_toggle_pulse;

  // AGU outputs
  logic [N-1:0][ADDR_W-1:0] agu_act_addr, agu_wgt_addr, agu_out_addr;
  logic [N-1:0]              agu_act_valid, agu_wgt_valid, agu_out_valid;
  logic                      agu_last_addr_pulse;
  logic                      agu_busy;

  // Skew FIFO signals
  logic [N-1:0] skew_act_full, skew_wgt_full;
  logic         skew_act_empty, skew_wgt_empty;

  // SRAM read data
  logic [N-1:0][DATA_W-1:0] sram_act_rdata, sram_wgt_rdata;
  logic [N-1:0][ACC_W-1:0]  sram_out_fill_rdata;

  // bank_rd_mux pipeline outputs
  logic [N-1:0][DATA_W-1:0] mux_act_data, mux_wgt_data;
  logic [N-1:0]              mux_act_valid, mux_wgt_valid;

  // buffer_toggle
  logic compute_buf_idx, fill_buf_idx_sig;

  // Fill decode buses
  logic [N-1:0]              fill_act_ce, fill_act_we;
  logic [N-1:0][ADDR_W-1:0] fill_act_addr;
  logic [N-1:0][DATA_W-1:0] fill_act_wdata;
  logic [N-1:0]              fill_wgt_ce, fill_wgt_we;
  logic [N-1:0][ADDR_W-1:0] fill_wgt_addr;
  logic [N-1:0][DATA_W-1:0] fill_wgt_wdata;
  logic [N-1:0]              fill_out_ce;
  logic [N-1:0][ADDR_W-1:0] fill_out_addr_bus;

  // SRAM read-latency compensation (1-cycle delay of compute_ce)
  logic [N-1:0] act_ce_d1, wgt_ce_d1;

  // Fill handshake (latch sticky-on after at least one fill transaction,
  // cleared on S_DONE so next tile re-arms; this provides a stable
  // i_fill_complete level for tile_ctrl_fsm.S_FILL_WAIT).
  logic fill_arrived_q;
  logic fill_complete;

  // ---------------------------------------------------------------
  // Continuous assignments
  // ---------------------------------------------------------------
  assign o_buffer_idx  = compute_buf_idx;
  assign o_fill_ready  = 1'b1;
  assign fill_complete = fill_arrived_q | i_fill_valid;  // level once a fill has been received
  assign o_fill_done   = i_fill_valid;                   // per-transaction ack

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      fill_arrived_q <= 1'b0;
    end else if (i_fill_valid) begin
      fill_arrived_q <= 1'b1;
    end else if (o_tile_done) begin
      fill_arrived_q <= 1'b0;  // re-arm for next tile
    end
  end

  // Suppress unused (IRQ enable routed to APB status only)
  logic unused_ctrl_irq_en;
  assign unused_ctrl_irq_en = ctrl_irq_en;

  // Suppress agu_busy (visible externally as o_tile_busy via FSM)
  logic unused_agu_busy;
  assign unused_agu_busy = agu_busy;

  // Suppress agu_out_valid (phase 4: drain gating external to top)
  logic [N-1:0] unused_agu_out_valid;
  assign unused_agu_out_valid = agu_out_valid;

  // o_fill_rdata: return OUT bank data on read; ACT/WGT are write-only from fill port
  always_comb begin
    o_fill_rdata = '0;
    for (int k = 0; k < N; k++) begin
      if (i_fill_bank_idx == 4'(k) && i_fill_target == 2'd2)
        o_fill_rdata = sram_out_fill_rdata[k];
    end
  end

  // ---------------------------------------------------------------
  // SRAM fill decode: fan out single-bank fill to N-wide buses
  // ---------------------------------------------------------------
  always_comb begin
    fill_act_ce       = '0;  fill_act_we       = '0;
    fill_act_addr     = '0;  fill_act_wdata    = '0;
    fill_wgt_ce       = '0;  fill_wgt_we       = '0;
    fill_wgt_addr     = '0;  fill_wgt_wdata    = '0;
    fill_out_ce       = '0;  fill_out_addr_bus = '0;

    for (int k = 0; k < N; k++) begin
      if (i_fill_valid && (i_fill_bank_idx == 4'(k))) begin
        if (i_fill_target == 2'd0) begin
          fill_act_ce[k]    = 1'b1;
          fill_act_we[k]    = i_fill_we;
          fill_act_addr[k]  = i_fill_addr;
          fill_act_wdata[k] = i_fill_wdata[DATA_W-1:0];
        end
        if (i_fill_target == 2'd1) begin
          fill_wgt_ce[k]    = 1'b1;
          fill_wgt_we[k]    = i_fill_we;
          fill_wgt_addr[k]  = i_fill_addr;
          fill_wgt_wdata[k] = i_fill_wdata[DATA_W-1:0];
        end
        if (i_fill_target == 2'd2) begin
          fill_out_ce[k]       = 1'b1;
          fill_out_addr_bus[k] = i_fill_addr;
        end
      end
    end
  end

  // ---------------------------------------------------------------
  // SRAM 1-cycle read latency compensation for bank_rd_mux valid
  // ---------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      act_ce_d1 <= '0;
      wgt_ce_d1 <= '0;
    end else begin
      act_ce_d1 <= agu_act_valid;
      wgt_ce_d1 <= agu_wgt_valid;
    end
  end

  // ---------------------------------------------------------------
  // Sub-module instances
  // ---------------------------------------------------------------

  apb_regfile u_apb_regfile (
      .clk                 (clk),
      .rst_n               (rst_n),
      .i_psel              (i_psel),
      .i_penable           (i_penable),
      .i_pwrite            (i_pwrite),
      .i_paddr             (i_paddr),
      .i_pwdata            (i_pwdata),
      .o_prdata            (o_prdata),
      .o_pready            (o_pready),
      .i_configure_pulse   (fsm_agu_tile_start),
      .i_tile_busy         (o_tile_busy),
      .i_status_done       (o_tile_done),
      .i_status_error      (1'b0),
      .i_status_buffer_idx (compute_buf_idx),
      .o_ctrl_enable       (ctrl_enable),
      .o_ctrl_tile_start   (ctrl_tile_start),
      .o_ctrl_irq_en       (ctrl_irq_en),
      .o_mode_dataflow     (mode_dataflow),
      .o_tile_M            (tile_M),
      .o_tile_N            (tile_N),
      .o_tile_K            (tile_K),
      .o_tile_batch        (tile_batch),
      .o_act_base          (act_base),
      .o_act_stride_m      (act_stride_m),
      .o_act_stride_k      (act_stride_k),
      .o_act_stride_batch  (act_stride_batch),
      .o_wgt_base          (wgt_base),
      .o_wgt_stride_k      (wgt_stride_k),
      .o_wgt_stride_n      (wgt_stride_n),
      .o_wgt_stride_batch  (wgt_stride_batch),
      .o_out_base          (out_base),
      .o_out_stride_m      (out_stride_m),
      .o_out_stride_n      (out_stride_n),
      .o_out_stride_batch  (out_stride_batch)
  );

  tile_ctrl_fsm #(.N(N)) u_tile_ctrl_fsm (
      .clk                   (clk),
      .rst_n                 (rst_n),
      .i_enable              (ctrl_enable),
      .i_tile_start          (ctrl_tile_start),
      .i_tile_abort          (i_tile_abort),
      .i_mode_select         (mode_dataflow),
      .i_fill_complete       (fill_complete),
      .i_agu_last_addr       (agu_last_addr_pulse),
      .i_skew_empty          ({skew_wgt_empty, skew_act_empty}),
      .i_sa_ready_any        (|i_sa_act_ready),
      .o_tile_busy           (o_tile_busy),
      .o_tile_done           (o_tile_done),
      .o_irq                 (o_irq),
      .o_agu_tile_start      (fsm_agu_tile_start),
      .o_agu_mode            (fsm_agu_mode),
      .o_skew_drain_req      (fsm_skew_drain_req),
      .o_buffer_toggle_pulse (fsm_buffer_toggle_pulse)
  );

  agu #(
      .N        (N),
      .ADDR_W   (ADDR_W),
      .STRIDE_W (STRIDE_W),
      .BOUND_W  (BOUND_W)
  ) u_agu (
      .clk                  (clk),
      .rst_n                (rst_n),
      .i_tile_start         (fsm_agu_tile_start),
      .i_mode_select        (fsm_agu_mode),
      .i_tile_bound_M       (tile_M),
      .i_tile_bound_N       (tile_N),
      .i_tile_bound_K       (tile_K),
      .i_tile_bound_batch   (tile_batch),
      .i_act_base           (act_base),
      .i_wgt_base           (wgt_base),
      .i_out_base           (out_base),
      .i_act_stride_M       (act_stride_m),
      .i_act_stride_K       (act_stride_k),
      .i_act_stride_batch   (act_stride_batch),
      .i_wgt_stride_K       (wgt_stride_k),
      .i_wgt_stride_N       (wgt_stride_n),
      .i_wgt_stride_batch   (wgt_stride_batch),
      .i_out_stride_M       (out_stride_m),
      .i_out_stride_N       (out_stride_n),
      .i_out_stride_batch   (out_stride_batch),
      .i_skew_act_full      (skew_act_full),
      .i_skew_wgt_full      (skew_wgt_full),
      .i_drain_active       (fsm_skew_drain_req),
      .o_act_addr           (agu_act_addr),
      .o_wgt_addr           (agu_wgt_addr),
      .o_out_addr           (agu_out_addr),
      .o_act_addr_valid     (agu_act_valid),
      .o_wgt_addr_valid     (agu_wgt_valid),
      .o_out_addr_valid     (agu_out_valid),
      .o_last_addr_pulse    (agu_last_addr_pulse),
      .o_agu_busy           (agu_busy)
  );

  buffer_toggle u_buffer_toggle (
      .clk               (clk),
      .rst_n             (rst_n),
      .i_compute_toggle  (fsm_buffer_toggle_pulse),
      .i_fill_done       (fill_complete),
      .o_compute_buf_idx (compute_buf_idx),
      .o_fill_buf_idx    (fill_buf_idx_sig)
  );

  sram_act_bank_group #(
      .N      (N),
      .DATA_W (DATA_W),
      .ADDR_W (ADDR_W)
  ) u_sram_act_bank_group (
      .clk               (clk),
      .rst_n             (rst_n),
      .i_compute_ce      (agu_act_valid),
      .i_compute_addr    (agu_act_addr),
      .o_compute_rdata   (sram_act_rdata),
      .i_fill_ce         (fill_act_ce),
      .i_fill_we         (fill_act_we),
      .i_fill_addr       (fill_act_addr),
      .i_fill_wdata      (fill_act_wdata),
      .i_compute_buf_idx (compute_buf_idx),
      .i_fill_buf_idx    (fill_buf_idx_sig)
  );

  sram_wgt_bank_group #(
      .N      (N),
      .DATA_W (DATA_W),
      .ADDR_W (ADDR_W)
  ) u_sram_wgt_bank_group (
      .clk               (clk),
      .rst_n             (rst_n),
      .i_compute_ce      (agu_wgt_valid),
      .i_compute_addr    (agu_wgt_addr),
      .o_compute_rdata   (sram_wgt_rdata),
      .i_fill_ce         (fill_wgt_ce),
      .i_fill_we         (fill_wgt_we),
      .i_fill_addr       (fill_wgt_addr),
      .i_fill_wdata      (fill_wgt_wdata),
      .i_compute_buf_idx (compute_buf_idx),
      .i_fill_buf_idx    (fill_buf_idx_sig)
  );

  sram_out_bank_group #(
      .N      (N),
      .ACC_W  (ACC_W),
      .ADDR_W (ADDR_W)
  ) u_sram_out_bank_group (
      .clk               (clk),
      .rst_n             (rst_n),
      .i_sa_valid        (i_sa_out_valid),
      .i_sa_data         (i_sa_out_data),
      .i_sa_waddr        (agu_out_addr),
      .o_sa_ready        (o_sa_out_ready),
      .i_fill_ce         (fill_out_ce),
      .i_fill_addr       (fill_out_addr_bus),
      .o_fill_rdata      (sram_out_fill_rdata),
      .i_compute_buf_idx (compute_buf_idx),
      .i_fill_buf_idx    (fill_buf_idx_sig)
  );

  bank_rd_mux_act #(.N(N), .DATA_W(DATA_W)) u_bank_rd_mux_act (
      .clk      (clk),
      .rst_n    (rst_n),
      .i_rdata  (sram_act_rdata),
      .i_rvalid (act_ce_d1),
      .o_data   (mux_act_data),
      .o_valid  (mux_act_valid)
  );

  bank_rd_mux_wgt #(.N(N), .DATA_W(DATA_W)) u_bank_rd_mux_wgt (
      .clk      (clk),
      .rst_n    (rst_n),
      .i_rdata  (sram_wgt_rdata),
      .i_rvalid (wgt_ce_d1),
      .o_data   (mux_wgt_data),
      .o_valid  (mux_wgt_valid)
  );

  skew_fifo_act #(.N(N), .DATA_W(DATA_W)) u_skew_fifo_act (
      .clk          (clk),
      .rst_n        (rst_n),
      .i_push_valid (mux_act_valid),
      .i_push_data  (mux_act_data),
      .i_pop_ready  (i_sa_act_ready),
      .i_drain_req  (fsm_skew_drain_req),
      .o_pop_valid  (o_sa_act_valid),
      .o_pop_data   (o_sa_act_data),
      .o_skew_empty (skew_act_empty),
      .o_skew_full  (skew_act_full)
  );

  skew_fifo_wgt #(.N(N), .DATA_W(DATA_W)) u_skew_fifo_wgt (
      .clk          (clk),
      .rst_n        (rst_n),
      .i_push_valid (mux_wgt_valid),
      .i_push_data  (mux_wgt_data),
      .i_pop_ready  (i_sa_wgt_ready),
      .i_drain_req  (fsm_skew_drain_req),
      .o_pop_valid  (o_sa_wgt_valid),
      .o_pop_data   (o_sa_wgt_data),
      .o_skew_empty (skew_wgt_empty),
      .o_skew_full  (skew_wgt_full)
  );

endmodule
