// apb_regfile.sv — APB slave with shadow-commit register file (24 regs × 32 b).
// μArch: docs/phase-3-uarch/apb_regfile.md. Iron: REQ-F-006, REQ-F-007, REQ-A-009, REQ-U-002.

module apb_regfile (
    input  logic        clk,           // == sys_clk per REQ-U-002
    input  logic        rst_n,         // == sys_rst_n per REQ-U-002
    // APB slave
    input  logic        i_psel,
    input  logic        i_penable,
    input  logic        i_pwrite,
    input  logic [11:0] i_paddr,
    input  logic [31:0] i_pwdata,
    output logic [31:0] o_prdata,
    output logic        o_pready,
    // Commit trigger
    input  logic        i_configure_pulse,  // from tile_ctrl_fsm S_CONFIGURE entry
    input  logic        i_tile_busy,
    // Live status fan-in
    input  logic        i_status_done,
    input  logic        i_status_error,
    input  logic        i_status_buffer_idx,
    // Outputs to AGU / FSM
    output logic        o_ctrl_enable,
    output logic        o_ctrl_tile_start,
    output logic        o_ctrl_irq_en,
    output logic [1:0]  o_mode_dataflow,
    output logic [11:0] o_tile_M,
    output logic [11:0] o_tile_N,
    output logic [11:0] o_tile_K,
    output logic [11:0] o_tile_batch,
    output logic [31:0] o_act_base,
    output logic [31:0] o_act_stride_m,
    output logic [31:0] o_act_stride_k,
    output logic [31:0] o_act_stride_batch,
    output logic [31:0] o_wgt_base,
    output logic [31:0] o_wgt_stride_k,
    output logic [31:0] o_wgt_stride_n,
    output logic [31:0] o_wgt_stride_batch,
    output logic [31:0] o_out_base,
    output logic [31:0] o_out_stride_m,
    output logic [31:0] o_out_stride_n,
    output logic [31:0] o_out_stride_batch
);

  // ----------------------------------------------------------------------
  // APB FSM
  // ----------------------------------------------------------------------
  typedef enum logic [1:0] {
      A_IDLE   = 2'd0,
      A_SETUP  = 2'd1,
      A_ACCESS = 2'd2
  } apb_state_e;

  apb_state_e apb_state_q, apb_state_d;

  always_comb begin
    apb_state_d = apb_state_q;
    unique case (apb_state_q)
      A_IDLE:   if (i_psel) apb_state_d = i_penable ? A_ACCESS : A_SETUP;
      A_SETUP:  if (i_psel &&  i_penable) apb_state_d = A_ACCESS;
      A_ACCESS: apb_state_d = A_IDLE;
      default:  apb_state_d = A_IDLE;
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) apb_state_q <= A_IDLE;
    else        apb_state_q <= apb_state_d;
  end

  assign o_pready = (apb_state_q == A_ACCESS);

  // ----------------------------------------------------------------------
  // Register address map (offset bits [11:2])
  // ----------------------------------------------------------------------
  localparam logic [11:0] L_REG_CTRL         = 12'h000;
  localparam logic [11:0] L_REG_STATUS       = 12'h004;
  localparam logic [11:0] L_REG_MODE         = 12'h008;
  localparam logic [11:0] L_REG_TILE_M       = 12'h010;
  localparam logic [11:0] L_REG_TILE_N       = 12'h014;
  localparam logic [11:0] L_REG_TILE_K       = 12'h018;
  localparam logic [11:0] L_REG_TILE_BATCH   = 12'h01C;
  localparam logic [11:0] L_REG_ACT_BASE     = 12'h020;
  localparam logic [11:0] L_REG_ACT_STR_M    = 12'h024;
  localparam logic [11:0] L_REG_ACT_STR_K    = 12'h028;
  localparam logic [11:0] L_REG_ACT_STR_B    = 12'h02C;
  localparam logic [11:0] L_REG_WGT_BASE     = 12'h030;
  localparam logic [11:0] L_REG_WGT_STR_K    = 12'h034;
  localparam logic [11:0] L_REG_WGT_STR_N    = 12'h038;
  localparam logic [11:0] L_REG_WGT_STR_B    = 12'h03C;
  localparam logic [11:0] L_REG_OUT_BASE     = 12'h040;
  localparam logic [11:0] L_REG_OUT_STR_M    = 12'h044;
  localparam logic [11:0] L_REG_OUT_STR_N    = 12'h048;
  localparam logic [11:0] L_REG_OUT_STR_B    = 12'h04C;
  localparam logic [11:0] L_REG_IRQ_CLR      = 12'h058;
  localparam logic [11:0] L_REG_IRQ_STATUS   = 12'h05C;

  // CTRL bits
  // [0] enable (continuous), [1] tile_start (W1P), [2] soft_rst (W1P), [3] irq_en
  logic ctrl_enable_q;
  logic ctrl_irq_en_q;
  logic tile_start_pulse;

  // Shadow + main register storage.
  // main_mode_q[31:2] and main_tile_*_q[31:12] are unused: upper bits stored for SW visibility
  // but only lower slices drive AGU/FSM. Suppress by design.
  /* verilator lint_off UNUSEDSIGNAL */
  logic [31:0] shadow_mode_q,         main_mode_q;
  logic [31:0] shadow_tile_m_q,       main_tile_m_q;
  logic [31:0] shadow_tile_n_q,       main_tile_n_q;
  logic [31:0] shadow_tile_k_q,       main_tile_k_q;
  logic [31:0] shadow_tile_b_q,       main_tile_b_q;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] shadow_act_base_q,     main_act_base_q;
  logic [31:0] shadow_act_sm_q,       main_act_sm_q;
  logic [31:0] shadow_act_sk_q,       main_act_sk_q;
  logic [31:0] shadow_act_sb_q,       main_act_sb_q;
  logic [31:0] shadow_wgt_base_q,     main_wgt_base_q;
  logic [31:0] shadow_wgt_sk_q,       main_wgt_sk_q;
  logic [31:0] shadow_wgt_sn_q,       main_wgt_sn_q;
  logic [31:0] shadow_wgt_sb_q,       main_wgt_sb_q;
  logic [31:0] shadow_out_base_q,     main_out_base_q;
  logic [31:0] shadow_out_sm_q,       main_out_sm_q;
  logic [31:0] shadow_out_sn_q,       main_out_sn_q;
  logic [31:0] shadow_out_sb_q,       main_out_sb_q;

  // IRQ status (sticky)
  logic irq_done_q, irq_error_q;

  // Write strobe (ACCESS phase, write transaction)
  logic wr_en;
  assign wr_en = (apb_state_q == A_ACCESS) && i_pwrite && i_psel && i_penable;

  // ----------------------------------------------------------------------
  // Register write (shadow side; CTRL is direct)
  // ----------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ctrl_enable_q   <= 1'b0;
      ctrl_irq_en_q   <= 1'b0;
      tile_start_pulse <= 1'b0;
      shadow_mode_q     <= '0; shadow_tile_m_q <= '0; shadow_tile_n_q <= '0;
      shadow_tile_k_q   <= '0; shadow_tile_b_q <= '0;
      shadow_act_base_q <= '0; shadow_act_sm_q <= '0; shadow_act_sk_q <= '0; shadow_act_sb_q <= '0;
      shadow_wgt_base_q <= '0; shadow_wgt_sk_q <= '0; shadow_wgt_sn_q <= '0; shadow_wgt_sb_q <= '0;
      shadow_out_base_q <= '0; shadow_out_sm_q <= '0; shadow_out_sn_q <= '0; shadow_out_sb_q <= '0;
      irq_done_q  <= 1'b0;
      irq_error_q <= 1'b0;
    end else begin
      if (i_psel) begin
      end
      tile_start_pulse <= 1'b0;  // default deassert (W1P)

      if (wr_en) begin
        unique case (i_paddr)
          L_REG_CTRL: begin
            ctrl_enable_q    <= i_pwdata[0];
            tile_start_pulse <= i_pwdata[1];
            ctrl_irq_en_q    <= i_pwdata[3];
          end
          L_REG_MODE:       shadow_mode_q     <= i_pwdata;
          L_REG_TILE_M:     shadow_tile_m_q   <= i_pwdata;
          L_REG_TILE_N:     shadow_tile_n_q   <= i_pwdata;
          L_REG_TILE_K:     shadow_tile_k_q   <= i_pwdata;
          L_REG_TILE_BATCH: shadow_tile_b_q   <= i_pwdata;
          L_REG_ACT_BASE:   shadow_act_base_q <= i_pwdata;
          L_REG_ACT_STR_M:  shadow_act_sm_q   <= i_pwdata;
          L_REG_ACT_STR_K:  shadow_act_sk_q   <= i_pwdata;
          L_REG_ACT_STR_B:  shadow_act_sb_q   <= i_pwdata;
          L_REG_WGT_BASE:   shadow_wgt_base_q <= i_pwdata;
          L_REG_WGT_STR_K:  shadow_wgt_sk_q   <= i_pwdata;
          L_REG_WGT_STR_N:  shadow_wgt_sn_q   <= i_pwdata;
          L_REG_WGT_STR_B:  shadow_wgt_sb_q   <= i_pwdata;
          L_REG_OUT_BASE:   shadow_out_base_q <= i_pwdata;
          L_REG_OUT_STR_M:  shadow_out_sm_q   <= i_pwdata;
          L_REG_OUT_STR_N:  shadow_out_sn_q   <= i_pwdata;
          L_REG_OUT_STR_B:  shadow_out_sb_q   <= i_pwdata;
          L_REG_IRQ_CLR: begin
            if (i_pwdata[0]) irq_done_q  <= 1'b0;
            if (i_pwdata[1]) irq_error_q <= 1'b0;
          end
          default: ;  // RO or hole
        endcase
      end

      // IRQ status sticky updates (live status latches edge)
      if (i_status_done)  irq_done_q  <= 1'b1;
      if (i_status_error) irq_error_q <= 1'b1;
    end
  end

  // ----------------------------------------------------------------------
  // Shadow → Main commit on i_configure_pulse
  // ----------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      main_mode_q     <= '0; main_tile_m_q <= '0; main_tile_n_q <= '0;
      main_tile_k_q   <= '0; main_tile_b_q <= '0;
      main_act_base_q <= '0; main_act_sm_q <= '0; main_act_sk_q <= '0; main_act_sb_q <= '0;
      main_wgt_base_q <= '0; main_wgt_sk_q <= '0; main_wgt_sn_q <= '0; main_wgt_sb_q <= '0;
      main_out_base_q <= '0; main_out_sm_q <= '0; main_out_sn_q <= '0; main_out_sb_q <= '0;
    end else if (i_configure_pulse) begin
      main_mode_q     <= shadow_mode_q;
      main_tile_m_q   <= shadow_tile_m_q;
      main_tile_n_q   <= shadow_tile_n_q;
      main_tile_k_q   <= shadow_tile_k_q;
      main_tile_b_q   <= shadow_tile_b_q;
      main_act_base_q <= shadow_act_base_q;
      main_act_sm_q   <= shadow_act_sm_q;
      main_act_sk_q   <= shadow_act_sk_q;
      main_act_sb_q   <= shadow_act_sb_q;
      main_wgt_base_q <= shadow_wgt_base_q;
      main_wgt_sk_q   <= shadow_wgt_sk_q;
      main_wgt_sn_q   <= shadow_wgt_sn_q;
      main_wgt_sb_q   <= shadow_wgt_sb_q;
      main_out_base_q <= shadow_out_base_q;
      main_out_sm_q   <= shadow_out_sm_q;
      main_out_sn_q   <= shadow_out_sn_q;
      main_out_sb_q   <= shadow_out_sb_q;
    end
  end

  // ----------------------------------------------------------------------
  // Read mux (returns shadow values; STATUS/IRQ_STATUS are live)
  // ----------------------------------------------------------------------
  always_comb begin
    unique case (i_paddr)
      L_REG_CTRL:       o_prdata = {28'd0, ctrl_irq_en_q, 1'b0, 1'b0, ctrl_enable_q};
      L_REG_STATUS:     o_prdata = {28'd0, i_status_buffer_idx, i_status_error, i_status_done, i_tile_busy};
      L_REG_MODE:       o_prdata = shadow_mode_q;
      L_REG_TILE_M:     o_prdata = shadow_tile_m_q;
      L_REG_TILE_N:     o_prdata = shadow_tile_n_q;
      L_REG_TILE_K:     o_prdata = shadow_tile_k_q;
      L_REG_TILE_BATCH: o_prdata = shadow_tile_b_q;
      L_REG_ACT_BASE:   o_prdata = shadow_act_base_q;
      L_REG_ACT_STR_M:  o_prdata = shadow_act_sm_q;
      L_REG_ACT_STR_K:  o_prdata = shadow_act_sk_q;
      L_REG_ACT_STR_B:  o_prdata = shadow_act_sb_q;
      L_REG_WGT_BASE:   o_prdata = shadow_wgt_base_q;
      L_REG_WGT_STR_K:  o_prdata = shadow_wgt_sk_q;
      L_REG_WGT_STR_N:  o_prdata = shadow_wgt_sn_q;
      L_REG_WGT_STR_B:  o_prdata = shadow_wgt_sb_q;
      L_REG_OUT_BASE:   o_prdata = shadow_out_base_q;
      L_REG_OUT_STR_M:  o_prdata = shadow_out_sm_q;
      L_REG_OUT_STR_N:  o_prdata = shadow_out_sn_q;
      L_REG_OUT_STR_B:  o_prdata = shadow_out_sb_q;
      L_REG_IRQ_STATUS: o_prdata = {30'd0, irq_error_q, irq_done_q};
      default:          o_prdata = 32'd0;
    endcase
  end

  // ----------------------------------------------------------------------
  // Output bundles to FSM/AGU
  // ----------------------------------------------------------------------
  assign o_ctrl_enable      = ctrl_enable_q;
  assign o_ctrl_tile_start  = tile_start_pulse;
  assign o_ctrl_irq_en      = ctrl_irq_en_q;
  assign o_mode_dataflow    = main_mode_q[1:0];
  assign o_tile_M           = main_tile_m_q[11:0];
  assign o_tile_N           = main_tile_n_q[11:0];
  assign o_tile_K           = main_tile_k_q[11:0];
  assign o_tile_batch       = main_tile_b_q[11:0];
  assign o_act_base         = main_act_base_q;
  assign o_act_stride_m     = main_act_sm_q;
  assign o_act_stride_k     = main_act_sk_q;
  assign o_act_stride_batch = main_act_sb_q;
  assign o_wgt_base         = main_wgt_base_q;
  assign o_wgt_stride_k     = main_wgt_sk_q;
  assign o_wgt_stride_n     = main_wgt_sn_q;
  assign o_wgt_stride_batch = main_wgt_sb_q;
  assign o_out_base         = main_out_base_q;
  assign o_out_stride_m     = main_out_sm_q;
  assign o_out_stride_n     = main_out_sn_q;
  assign o_out_stride_batch = main_out_sb_q;

endmodule
