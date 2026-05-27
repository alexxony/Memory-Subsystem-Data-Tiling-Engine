// buffer_toggle.sv — Ping-pong index generator for compute/fill SRAM bank halves.
// μArch: docs/phase-3-uarch/buffer_toggle.md. Iron: REQ-F-001, REQ-F-010, REQ-F-011.
// Reset values (compute=0, fill=1) ensure ping-pong starts on disjoint halves.

module buffer_toggle (
    input  logic clk,
    input  logic rst_n,
    input  logic i_compute_toggle,  // 1-cyc pulse from tile_ctrl_fsm.S_DONE
    input  logic i_fill_done,        // 1-cyc pulse from sram_fill_interface
    output logic o_compute_buf_idx,
    output logic o_fill_buf_idx
);

  logic compute_buf_idx_q;
  logic fill_buf_idx_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      compute_buf_idx_q <= 1'b0;
      fill_buf_idx_q    <= 1'b1;
    end else begin
      if (i_compute_toggle) compute_buf_idx_q <= ~compute_buf_idx_q;
      if (i_fill_done)      fill_buf_idx_q    <= ~fill_buf_idx_q;
    end
  end

  assign o_compute_buf_idx = compute_buf_idx_q;
  assign o_fill_buf_idx    = fill_buf_idx_q;

endmodule
