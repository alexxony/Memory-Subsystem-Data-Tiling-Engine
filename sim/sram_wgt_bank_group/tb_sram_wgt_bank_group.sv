// tb_sram_wgt_bank_group.sv — Unit test: sram_wgt_bank_group double-buffer.
// Interface identical to sram_act_bank_group — same test strategy.
// TC1: buf isolation  — fill bufA, compute_buf_idx=0 reads bufA while fill writes bufB.
// TC2: swap-read      — flip compute_buf_idx=1; compute reads bufB.
// TC3: multi-addr     — 4 addresses in bufB, swap, verify via compute.
// TC4: CE gating      — CE=0 must not change o_compute_rdata.
// Run: make sim TOP=tb_sram_wgt_bank_group \
//           TB=sim/sram_wgt_bank_group/tb_sram_wgt_bank_group.sv \
//           FILELIST=rtl/filelist_sram_wgt_bank_group.f \
//           BUILD_DIR=/tmp/sram_wgt_bg_build

module tb_sram_wgt_bank_group;
  localparam int N      = 4;
  localparam int DATA_W = 8;
  localparam int ADDR_W = 4;
  localparam int DEPTH  = 16;

  logic                     clk;
  logic                     rst_n;
  logic [N-1:0]             i_compute_ce;
  logic [N-1:0][ADDR_W-1:0] i_compute_addr;
  logic [N-1:0][DATA_W-1:0] o_compute_rdata;
  logic [N-1:0]             i_fill_ce;
  logic [N-1:0]             i_fill_we;
  logic [N-1:0][ADDR_W-1:0] i_fill_addr;
  logic [N-1:0][DATA_W-1:0] i_fill_wdata;
  logic                     i_compute_buf_idx;
  logic                     i_fill_buf_idx;

  sram_wgt_bank_group #(.N(N), .DATA_W(DATA_W), .ADDR_W(ADDR_W), .DEPTH(DEPTH)) dut (.*);

  initial clk = 1'b0;
  always #5 clk = ~clk;

  task automatic do_fill(input int k,
                         input logic [ADDR_W-1:0] addr,
                         input logic [DATA_W-1:0] data);
    @(negedge clk);
    i_fill_ce    = '0; i_fill_we    = '0;
    i_fill_ce[k] = 1'b1; i_fill_we[k] = 1'b1;
    i_fill_addr[k] = addr; i_fill_wdata[k] = data;
    @(posedge clk); #1;
    i_fill_ce = '0; i_fill_we = '0;
  endtask

  task automatic do_compute_read(input int k, input logic [ADDR_W-1:0] addr);
    @(negedge clk);
    i_compute_ce    = '0;
    i_compute_ce[k] = 1'b1;
    i_compute_addr[k] = addr;
    @(posedge clk); #1;
    i_compute_ce = '0;
  endtask

  int                fail_count;
  logic [DATA_W-1:0] prev_rdata;

  initial begin
    fail_count        = 0;
    prev_rdata        = '0;
    rst_n             = 1'b0;
    i_compute_ce      = '0; i_compute_addr  = '0;
    i_fill_ce         = '0; i_fill_we       = '0;
    i_fill_addr       = '0; i_fill_wdata    = '0;
    i_compute_buf_idx = 1'b0;
    i_fill_buf_idx    = 1'b1;
    repeat(2) @(posedge clk); #1;
    rst_n = 1'b1;
    repeat(2) @(posedge clk); #1;

    // --- Phase A: compute_buf_idx=1 → fill→bufA, compute→bufB ---
    i_compute_buf_idx = 1'b1;
    for (int b = 0; b < N; b++)
      do_fill(b, 4'd2, 8'(8'h50 + b));

    // TC1: isolation — compute_buf_idx=0 (compute→bufA), fill writes bufB.
    // Compute must return bufA values (0x50+b), not bufB writes.
    i_compute_buf_idx = 1'b0;
    for (int b = 0; b < N; b++)
      do_fill(b, 4'd2, 8'(8'h70 + b));
    for (int b = 0; b < N; b++) begin
      do_compute_read(b, 4'd2);
      if (o_compute_rdata[b] !== 8'(8'h50 + b)) begin
        $display("[FAIL] TC1 isolation bank%0d: got %0h exp %0h",
                 b, o_compute_rdata[b], 8'(8'h50 + b));
        fail_count++;
      end
    end

    // TC2: swap-read — compute_buf_idx=1 → compute reads bufB (0x70+b).
    i_compute_buf_idx = 1'b1;
    for (int b = 0; b < N; b++) begin
      do_compute_read(b, 4'd2);
      if (o_compute_rdata[b] !== 8'(8'h70 + b)) begin
        $display("[FAIL] TC2 swap bank%0d: got %0h exp %0h",
                 b, o_compute_rdata[b], 8'(8'h70 + b));
        fail_count++;
      end
    end

    // TC3: multi-addr — 4 addrs filled in bufB (compute_buf_idx=0 → fill→bufB), then swap.
    i_compute_buf_idx = 1'b0;
    for (int a = 0; a < 4; a++)
      do_fill(1, 4'(a), 8'(8'hC0 + a));
    i_compute_buf_idx = 1'b1;
    for (int a = 0; a < 4; a++) begin
      do_compute_read(1, 4'(a));
      if (o_compute_rdata[1] !== 8'(8'hC0 + a)) begin
        $display("[FAIL] TC3 addr%0d: got %0h exp %0h",
                 a, o_compute_rdata[1], 8'(8'hC0 + a));
        fail_count++;
      end
    end

    // TC4: CE gating.
    do_compute_read(1, 4'd0);
    prev_rdata = o_compute_rdata[1];
    @(negedge clk);
    i_compute_ce      = '0;
    i_compute_addr[1] = 4'd2;
    @(posedge clk); #1;
    if (o_compute_rdata[1] !== prev_rdata) begin
      $display("[FAIL] TC4 CE=0: was %0h now %0h", prev_rdata, o_compute_rdata[1]);
      fail_count++;
    end

    if (fail_count == 0)
      $display("[PASS] sram_wgt_bank_group: all 4 test cases PASS");
    else
      $display("[FAIL] sram_wgt_bank_group: %0d failure(s)", fail_count);

    if (fail_count != 0) $fatal(1, "sram_wgt_bank_group unit test FAILED");
    $finish;
  end

  initial begin
    #50000;
    $fatal(1, "TIMEOUT: sram_wgt_bank_group TB exceeded 50000 time units");
  end
endmodule
