// sram_wgt_bank_group.sv — Mirror of sram_act_bank_group, col-bank semantics.
// μArch: docs/phase-3-uarch/sram_wgt_bank_group.md. Same REQ list as act.

module sram_wgt_bank_group #(
    parameter int N       = 16,
    parameter int DATA_W  = 8,
    parameter int ADDR_W  = 16,
    parameter int DEPTH   = 65536
) (
    input  logic                       clk,
    input  logic                       rst_n,
    input  logic [N-1:0]               i_compute_ce,
    input  logic [N-1:0][ADDR_W-1:0]   i_compute_addr,
    output logic [N-1:0][DATA_W-1:0]   o_compute_rdata,
    input  logic [N-1:0]               i_fill_ce,
    input  logic [N-1:0]               i_fill_we,
    input  logic [N-1:0][ADDR_W-1:0]   i_fill_addr,
    input  logic [N-1:0][DATA_W-1:0]   i_fill_wdata,
    input  logic                       i_compute_buf_idx,
    input  logic                       i_fill_buf_idx
);

  logic unused_rst_n;
  assign unused_rst_n = rst_n;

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
      if (i_compute_buf_idx == 1'b0) begin
        bufA_ce[k]    = i_compute_ce[k];
        bufA_we[k]    = 1'b0;
        bufA_addr[k]  = i_compute_addr[k];
        bufA_wdata[k] = '0;
        bufB_ce[k]    = i_fill_ce[k];
        bufB_we[k]    = i_fill_we[k];
        bufB_addr[k]  = i_fill_addr[k];
        bufB_wdata[k] = i_fill_wdata[k];
      end else begin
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

  always_comb begin
    for (int k = 0; k < N; k++) begin
      o_compute_rdata[k] = (i_compute_buf_idx == 1'b0) ? bufA_rdata[k] : bufB_rdata[k];
    end
  end

  logic unused_fill_idx;
  assign unused_fill_idx = i_fill_buf_idx;

  genvar gk;
  generate
    for (gk = 0; gk < N; gk = gk + 1) begin : gen_bank
      sram_sp #(.DEPTH(DEPTH), .WIDTH(DATA_W)) u_mem_bufA (
          .clk(clk), .i_ce(bufA_ce[gk]), .i_we(bufA_we[gk]),
          .i_addr(bufA_addr[gk]), .i_wdata(bufA_wdata[gk]), .o_rdata(bufA_rdata[gk])
      );
      sram_sp #(.DEPTH(DEPTH), .WIDTH(DATA_W)) u_mem_bufB (
          .clk(clk), .i_ce(bufB_ce[gk]), .i_we(bufB_we[gk]),
          .i_addr(bufB_addr[gk]), .i_wdata(bufB_wdata[gk]), .o_rdata(bufB_rdata[gk])
      );
    end
  endgenerate

endmodule
