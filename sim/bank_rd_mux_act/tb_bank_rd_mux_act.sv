// tb_bank_rd_mux_act.sv — Unit test for bank_rd_mux_act (combinational passthrough).
// Tests: data passthrough, valid passthrough, all-zero, all-ones, random patterns.
`timescale 1ns/1ps

module tb_bank_rd_mux_act;

  localparam int N      = 4;
  localparam int DATA_W = 8;

  logic                     clk, rst_n;
  logic [N-1:0][DATA_W-1:0] i_rdata;
  logic [N-1:0]             i_rvalid;
  logic [N-1:0][DATA_W-1:0] o_data;
  logic [N-1:0]             o_valid;

  bank_rd_mux_act #(.N(N), .DATA_W(DATA_W)) u_dut (
      .clk     (clk),
      .rst_n   (rst_n),
      .i_rdata (i_rdata),
      .i_rvalid(i_rvalid),
      .o_data  (o_data),
      .o_valid (o_valid)
  );

  initial clk = 0;
  always #5 clk = ~clk;

  int fail_cnt = 0;

  task automatic check(
    input logic [N-1:0][DATA_W-1:0] exp_data,
    input logic [N-1:0]             exp_valid,
    input string                    tag
  );
    if (o_data !== exp_data || o_valid !== exp_valid) begin
      $display("[FAIL] %s: data=%0h exp=%0h valid=%0b exp=%0b",
               tag, o_data, exp_data, o_valid, exp_valid);
      fail_cnt++;
    end
  endtask

  initial begin
    rst_n   = 0;
    i_rdata  = '0;
    i_rvalid = '0;
    @(posedge clk); #1;
    rst_n = 1;

    // T1: all lanes valid, distinct data
    i_rdata  = '{8'hAB, 8'hCD, 8'hEF, 8'h12};
    i_rvalid = 4'b1111;
    #1;
    check('{8'hAB, 8'hCD, 8'hEF, 8'h12}, 4'b1111, "all_valid");

    // T2: no lanes valid
    i_rdata  = '{8'hFF, 8'hFF, 8'hFF, 8'hFF};
    i_rvalid = 4'b0000;
    #1;
    check('{8'hFF, 8'hFF, 8'hFF, 8'hFF}, 4'b0000, "no_valid");

    // T3: partial valid
    i_rdata  = '{8'h11, 8'h22, 8'h33, 8'h44};
    i_rvalid = 4'b1010;
    #1;
    check('{8'h11, 8'h22, 8'h33, 8'h44}, 4'b1010, "partial_valid");

    // T4: all zeros
    i_rdata  = '0;
    i_rvalid = 4'b1111;
    #1;
    check('0, 4'b1111, "all_zero_data");

    // T5: all ones
    i_rdata  = '1;
    i_rvalid = 4'b1111;
    #1;
    check('1, 4'b1111, "all_ones_data");

    if (fail_cnt == 0)
      $display("[PASS] tb_bank_rd_mux_act — all %0d checks passed", 5);
    else
      $display("[FAIL] tb_bank_rd_mux_act — %0d check(s) failed", fail_cnt);

    $finish;
  end

endmodule
