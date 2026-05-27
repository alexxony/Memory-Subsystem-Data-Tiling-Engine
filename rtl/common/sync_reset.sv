// sync_reset.sv — Async assert, sync deassert reset synchronizer.
// REQ-F-011: reset propagates to defined idle within 4 cycles.

module sync_reset #(
    parameter int STAGES = 4
) (
    input  logic clk,
    input  logic i_async_rst_n,
    output logic o_sync_rst_n
);

  logic [STAGES-1:0] sync_chain;

  always_ff @(posedge clk or negedge i_async_rst_n) begin
    if (!i_async_rst_n) sync_chain <= '0;
    else                sync_chain <= {sync_chain[STAGES-2:0], 1'b1};
  end

  assign o_sync_rst_n = sync_chain[STAGES-1];

endmodule
