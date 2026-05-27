// sram_sp.sv — Single-port (1RW) SRAM behavioral wrapper.
// Synth-time replacement: vendor SRAM macro instantiation behind `ifdef SYNTHESIS.
// Phase 4 / REQ-U-001: SP wrapper for act/wgt/out banks. 1-cycle registered read.

module sram_sp #(
    parameter int DEPTH = 65536,
    parameter int WIDTH = 8
) (
    input  logic                       clk,
    input  logic                       i_ce,
    input  logic                       i_we,
    input  logic [$clog2(DEPTH)-1:0]   i_addr,
    input  logic [WIDTH-1:0]           i_wdata,
    output logic [WIDTH-1:0]           o_rdata
);

  /* verilator lint_off UNUSEDPARAM */
  localparam int L_ADDR_W = $clog2(DEPTH);  // reserved for synthesis macro swap
  /* verilator lint_on UNUSEDPARAM */

  // Behavioral storage (simulation only).
  logic [WIDTH-1:0] mem [0:DEPTH-1];

  always_ff @(posedge clk) begin
    if (i_ce) begin
      if (i_we) begin
        mem[i_addr] <= i_wdata;
        o_rdata     <= '0;
      end else begin
        o_rdata <= mem[i_addr];
      end
    end
  end

endmodule
