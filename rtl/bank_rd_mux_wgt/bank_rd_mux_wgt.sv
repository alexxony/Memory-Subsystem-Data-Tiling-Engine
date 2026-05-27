// bank_rd_mux_wgt.sv — Identical to bank_rd_mux_act (DATA_W=8, N=16).
// μArch: docs/phase-3-uarch/bank_rd_mux.md. Iron: REQ-F-008.

module bank_rd_mux_wgt #(
    parameter int N      = 16,
    parameter int DATA_W = 8
) (
    input  logic                       clk,
    input  logic                       rst_n,
    input  logic [N-1:0][DATA_W-1:0]   i_rdata,
    input  logic [N-1:0]               i_rvalid,
    output logic [N-1:0][DATA_W-1:0]   o_data,
    output logic [N-1:0]               o_valid
);

  logic [N-1:0][DATA_W-1:0] data_q;
  logic [N-1:0]             valid_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      data_q  <= '0;
      valid_q <= '0;
    end else begin
      for (int k = 0; k < N; k++) begin
        valid_q[k] <= i_rvalid[k];
        if (i_rvalid[k]) data_q[k] <= i_rdata[k];
      end
    end
  end

  assign o_data  = data_q;
  assign o_valid = valid_q;

endmodule
