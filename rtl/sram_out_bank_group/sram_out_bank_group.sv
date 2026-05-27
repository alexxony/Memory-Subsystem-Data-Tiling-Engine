// sram_out_bank_group.sv — 16 col-banks × paired SP macros, 32-bit accumulator width.
// μArch: docs/phase-3-uarch/sram_out_bank_group.md. Iron: REQ-F-001, REQ-F-009, REQ-F-010, REQ-A-003.

module sram_out_bank_group #(
    parameter int N       = 16,
    parameter int ACC_W   = 32,
    parameter int ADDR_W  = 16,
    parameter int DEPTH   = 65536
) (
    input  logic                       clk,
    input  logic                       rst_n,
    // SA south-edge writes (compute commit)
    input  logic [N-1:0]               i_sa_valid,
    input  logic [N-1:0][ACC_W-1:0]    i_sa_data,
    input  logic [N-1:0][ADDR_W-1:0]   i_sa_waddr,
    output logic [N-1:0]               o_sa_ready,
    // Fill/drain side (read)
    input  logic [N-1:0]               i_fill_ce,
    input  logic [N-1:0][ADDR_W-1:0]   i_fill_addr,
    output logic [N-1:0][ACC_W-1:0]    o_fill_rdata,
    // Buffer index
    input  logic                       i_compute_buf_idx,
    input  logic                       i_fill_buf_idx
);

  logic unused_rst_n;
  assign unused_rst_n = rst_n;
  logic unused_fill_idx;
  assign unused_fill_idx = i_fill_buf_idx;

  logic [N-1:0][ACC_W-1:0] bufA_rdata;
  logic [N-1:0][ACC_W-1:0] bufB_rdata;
  logic [N-1:0]            bufA_ce, bufA_we;
  logic [N-1:0][ADDR_W-1:0] bufA_addr;
  logic [N-1:0][ACC_W-1:0] bufA_wdata;
  logic [N-1:0]            bufB_ce, bufB_we;
  logic [N-1:0][ADDR_W-1:0] bufB_addr;
  logic [N-1:0][ACC_W-1:0] bufB_wdata;

  always_comb begin
    for (int k = 0; k < N; k++) begin
      if (i_compute_buf_idx == 1'b0) begin
        // Compute (SA writes) on bufA, fill (reads) on bufB.
        bufA_ce[k]    = i_sa_valid[k];
        bufA_we[k]    = i_sa_valid[k];
        bufA_addr[k]  = i_sa_waddr[k];
        bufA_wdata[k] = i_sa_data[k];

        bufB_ce[k]    = i_fill_ce[k];
        bufB_we[k]    = 1'b0;
        bufB_addr[k]  = i_fill_addr[k];
        bufB_wdata[k] = '0;
      end else begin
        bufB_ce[k]    = i_sa_valid[k];
        bufB_we[k]    = i_sa_valid[k];
        bufB_addr[k]  = i_sa_waddr[k];
        bufB_wdata[k] = i_sa_data[k];

        bufA_ce[k]    = i_fill_ce[k];
        bufA_we[k]    = 1'b0;
        bufA_addr[k]  = i_fill_addr[k];
        bufA_wdata[k] = '0;
      end
      o_fill_rdata[k] = (i_compute_buf_idx == 1'b0) ? bufB_rdata[k] : bufA_rdata[k];
      o_sa_ready[k]   = 1'b1;  // Always ready in steady state (REQ-F-008)
    end
  end

  genvar gk;
  generate
    for (gk = 0; gk < N; gk = gk + 1) begin : gen_bank
      sram_sp #(.DEPTH(DEPTH), .WIDTH(ACC_W)) u_mem_bufA (
          .clk(clk), .i_ce(bufA_ce[gk]), .i_we(bufA_we[gk]),
          .i_addr(bufA_addr[gk]), .i_wdata(bufA_wdata[gk]), .o_rdata(bufA_rdata[gk])
      );
      sram_sp #(.DEPTH(DEPTH), .WIDTH(ACC_W)) u_mem_bufB (
          .clk(clk), .i_ce(bufB_ce[gk]), .i_we(bufB_we[gk]),
          .i_addr(bufB_addr[gk]), .i_wdata(bufB_wdata[gk]), .o_rdata(bufB_rdata[gk])
      );
    end
  endgenerate

endmodule
