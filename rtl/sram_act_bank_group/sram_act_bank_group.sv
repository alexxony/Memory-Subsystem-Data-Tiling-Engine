// sram_act_bank_group.sv — 16 row-banks, each = paired SP SRAM macros (bufA, bufB).
// μArch: docs/phase-3-uarch/sram_act_bank_group.md. Iron: REQ-F-001, REQ-F-002, REQ-F-009, REQ-A-003, REQ-A-004, REQ-U-001, REQ-U-005.
// Total: 16 banks × 2 buffer halves = 32 SP macros, 64 KiB × 8 b per macro.

module sram_act_bank_group #(
    parameter int N       = 16,
    parameter int DATA_W  = 8,
    parameter int ADDR_W  = 16,
    parameter int DEPTH   = 65536
) (
    input  logic                       clk,
    input  logic                       rst_n,

    // Compute side (read)
    input  logic [N-1:0]               i_compute_ce,
    input  logic [N-1:0][ADDR_W-1:0]   i_compute_addr,
    output logic [N-1:0][DATA_W-1:0]   o_compute_rdata,

    // Fill side (write)
    input  logic [N-1:0]               i_fill_ce,
    input  logic [N-1:0]               i_fill_we,
    input  logic [N-1:0][ADDR_W-1:0]   i_fill_addr,
    input  logic [N-1:0][DATA_W-1:0]   i_fill_wdata,

    // Buffer index from buffer_toggle
    input  logic                       i_compute_buf_idx,
    input  logic                       i_fill_buf_idx
);

  // Reset hookup (SRAM macros have no functional reset — gated by ce).
  // suppress unused warning on rst_n
  logic unused_rst_n;
  assign unused_rst_n = rst_n;

  // Per-bank macro pair: bufA accessed when compute_buf_idx==0 OR fill_buf_idx==0.
  // Port mux: bufA gets compute when compute_buf_idx==0, fill when fill_buf_idx==0.
  // bufB symmetric.

  logic [N-1:0][DATA_W-1:0] bufA_rdata;
  logic [N-1:0][DATA_W-1:0] bufB_rdata;
  logic [N-1:0]             bufA_ce, bufA_we;
  logic [N-1:0][ADDR_W-1:0] bufA_addr;
  logic [N-1:0][DATA_W-1:0] bufA_wdata;
  logic [N-1:0]             bufB_ce, bufB_we;
  logic [N-1:0][ADDR_W-1:0] bufB_addr;
  logic [N-1:0][DATA_W-1:0] bufB_wdata;

  always_comb begin
    for (int k = 0; k < N; k++) begin
      // bufA accessed by compute when compute_buf_idx==0 (else fill writes bufA).
      // Disjoint: compute_buf_idx == ~fill_buf_idx (ping-pong invariant).
      if (i_compute_buf_idx == 1'b0) begin
        // Compute on bufA, fill on bufB.
        bufA_ce[k]    = i_compute_ce[k];
        bufA_we[k]    = 1'b0;
        bufA_addr[k]  = i_compute_addr[k];
        bufA_wdata[k] = '0;

        bufB_ce[k]    = i_fill_ce[k];
        bufB_we[k]    = i_fill_we[k];
        bufB_addr[k]  = i_fill_addr[k];
        bufB_wdata[k] = i_fill_wdata[k];
      end else begin
        // Compute on bufB, fill on bufA.
        bufB_ce[k]    = i_compute_ce[k];
        bufB_we[k]    = 1'b0;
        bufB_addr[k]  = i_compute_addr[k];
        bufB_wdata[k] = '0;

        bufA_ce[k]    = i_fill_ce[k];
        bufA_we[k]    = i_fill_we[k];
        bufA_addr[k]  = i_fill_addr[k];
        bufA_wdata[k] = i_fill_wdata[k];
      end
    end
  end

  // Compute rdata mux: read from active compute half.
  always_comb begin
    for (int k = 0; k < N; k++) begin
      o_compute_rdata[k] = (i_compute_buf_idx == 1'b0) ? bufA_rdata[k] : bufB_rdata[k];
    end
  end

  // Suppress fill_buf_idx unused if not used externally elsewhere.
  logic unused_fill_idx;
  assign unused_fill_idx = i_fill_buf_idx;

  // Instantiate 16 × 2 SP macros.
  genvar gk;
  generate
    for (gk = 0; gk < N; gk = gk + 1) begin : gen_bank
      sram_sp #(.DEPTH(DEPTH), .WIDTH(DATA_W)) u_mem_bufA (
          .clk    (clk),
          .i_ce   (bufA_ce[gk]),
          .i_we   (bufA_we[gk]),
          .i_addr (bufA_addr[gk]),
          .i_wdata(bufA_wdata[gk]),
          .o_rdata(bufA_rdata[gk])
      );

      sram_sp #(.DEPTH(DEPTH), .WIDTH(DATA_W)) u_mem_bufB (
          .clk    (clk),
          .i_ce   (bufB_ce[gk]),
          .i_we   (bufB_we[gk]),
          .i_addr (bufB_addr[gk]),
          .i_wdata(bufB_wdata[gk]),
          .o_rdata(bufB_rdata[gk])
      );
    end
  endgenerate

endmodule
