// tile_ctrl_fsm.sv — Tile lifecycle controller (8-state FSM).
// μArch: docs/phase-3-uarch/tile_ctrl_fsm.md. Iron: REQ-F-007, REQ-F-011, REQ-A-012, REQ-P-003.

module tile_ctrl_fsm #(
    parameter int N = 16
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       i_enable,
    input  logic       i_tile_start,
    input  logic       i_tile_abort,
    input  logic [1:0] i_mode_select,
    input  logic       i_fill_complete,
    input  logic       i_agu_last_addr,
    input  logic [1:0] i_skew_empty,
    input  logic       i_sa_ready_any,
    output logic       o_tile_busy,
    output logic       o_tile_done,
    output logic       o_irq,
    output logic       o_agu_tile_start,
    output logic [1:0] o_agu_mode,
    output logic       o_skew_drain_req,
    output logic       o_buffer_toggle_pulse
);

  typedef enum logic [2:0] {
      S_IDLE      = 3'd0,
      S_CONFIGURE = 3'd1,
      S_FILL_WAIT = 3'd2,
      S_COMPUTE   = 3'd3,
      S_DRAIN     = 3'd4,
      S_DONE      = 3'd5,
      S_ABORT     = 3'd6,
      S_RESERVED  = 3'd7
  } state_e;

  state_e state_q, state_d;

  localparam int L_DRAIN_W = 6;
  logic [L_DRAIN_W-1:0] drain_counter_q, drain_counter_d;
  logic [2:0]           abort_timer_q, abort_timer_d;
  logic [1:0]           mode_latched_q, mode_latched_d;

  // Suppress unused (informational signals not consumed in this controller).
  logic unused_sa_ready;
  assign unused_sa_ready = i_sa_ready_any;

  // Next-state logic
  always_comb begin
    state_d         = state_q;
    drain_counter_d = drain_counter_q;
    abort_timer_d   = abort_timer_q;
    mode_latched_d  = mode_latched_q;

    unique case (state_q)
      S_IDLE: begin
        if (i_tile_abort) begin
          state_d = S_ABORT;
          abort_timer_d = '0;
        end else if (i_enable && i_tile_start) begin
          state_d        = S_CONFIGURE;
          mode_latched_d = i_mode_select;
        end
      end
      S_CONFIGURE: begin
        if (i_tile_abort) begin
          state_d = S_ABORT;
          abort_timer_d = '0;
        end else begin
          state_d = S_FILL_WAIT;  // 1-cycle commit
        end
      end
      S_FILL_WAIT: begin
        if (i_tile_abort) begin
          state_d = S_ABORT;
          abort_timer_d = '0;
        end else if (i_fill_complete) begin
          state_d = S_COMPUTE;
        end
      end
      S_COMPUTE: begin
        if (i_tile_abort) begin
          state_d = S_ABORT;
          abort_timer_d = '0;
        end else if (i_agu_last_addr) begin
          state_d         = S_DRAIN;
          drain_counter_d = L_DRAIN_W'(2*N + 15);
        end
      end
      S_DRAIN: begin
        if (i_tile_abort) begin
          state_d = S_ABORT;
          abort_timer_d = '0;
        end else begin
          if (drain_counter_q > 0) drain_counter_d = drain_counter_q - 1'b1;
          if ((drain_counter_q == '0) && (i_skew_empty == 2'b11)) begin
            state_d = S_DONE;
          end
        end
      end
      S_DONE: begin
        state_d = S_IDLE;
      end
      S_ABORT: begin
        if (abort_timer_q < 3'd4) begin
          abort_timer_d = abort_timer_q + 1'b1;
        end else begin
          state_d = S_IDLE;
        end
      end
      default: state_d = S_IDLE;  // S_RESERVED
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q         <= S_IDLE;
      drain_counter_q <= '0;
      abort_timer_q   <= '0;
      mode_latched_q  <= '0;
    end else begin
      state_q         <= state_d;
      drain_counter_q <= drain_counter_d;
      abort_timer_q   <= abort_timer_d;
      mode_latched_q  <= mode_latched_d;
    end
  end

  // Outputs (mostly registered state-decode → some combinational level outputs).
  always_comb begin
    o_tile_busy           = (state_q != S_IDLE);
    o_tile_done           = (state_q == S_DONE);
    o_irq                 = (state_q == S_DONE);
    o_agu_tile_start      = (state_q == S_CONFIGURE);  // pulse on entry to S_FILL_WAIT
    o_agu_mode            = mode_latched_q;
    o_skew_drain_req      = (state_q == S_DRAIN);
    o_buffer_toggle_pulse = (state_q == S_DONE);
  end

endmodule
