// tb_sram_out_bank_group.sv — Unit test: sram_out_bank_group double-buffer.
// Interface differs from act/wgt: SA side writes (i_sa_valid/data/waddr),
// fill side reads (i_fill_ce/addr → o_fill_rdata). ACC_W=32.
// Buffer logic (from RTL):
//   compute_buf_idx=0: SA writes bufA, fill reads bufB.
//   compute_buf_idx=1: SA writes bufB, fill reads bufA.
// TC1: SA write isolation  — SA writes bufA (buf_idx=0), fill reads bufB → returns 0.
// TC2: swap-read           — flip buf_idx=1; fill reads bufA → returns SA-written data.
// TC3: all-bank walk       — N banks written + verified after swap.
// TC4: o_sa_ready          — always 1 regardless of state.
// TC5: fill CE gating      — CE=0 must not change o_fill_rdata.
// Run: make sim TOP=tb_sram_out_bank_group \
//           TB=sim/sram_out_bank_group/tb_sram_out_bank_group.sv \
//           FILELIST=rtl/filelist_sram_out_bank_group.f \
//           BUILD_DIR=/tmp/sram_out_bg_build

module tb_sram_out_bank_group;
  localparam int N      = 4;
  localparam int ACC_W  = 32;
  localparam int ADDR_W = 4;
  localparam int DEPTH  = 16;

  logic                     clk;
  logic                     rst_n;
  logic [N-1:0]             i_sa_valid;
  logic [N-1:0][ACC_W-1:0]  i_sa_data;
  logic [N-1:0][ADDR_W-1:0] i_sa_waddr;
  logic [N-1:0]             o_sa_ready;
  logic [N-1:0]             i_fill_ce;
  logic [N-1:0][ADDR_W-1:0] i_fill_addr;
  logic [N-1:0][ACC_W-1:0]  o_fill_rdata;
  logic                     i_compute_buf_idx;
  logic                     i_fill_buf_idx;

  sram_out_bank_group #(.N(N), .ACC_W(ACC_W), .ADDR_W(ADDR_W), .DEPTH(DEPTH)) dut (.*);

  initial clk = 1'b0;
  always #5 clk = ~clk;

  // SA write to bank k
  task automatic do_sa_write(input int k,
                             input logic [ADDR_W-1:0] addr,
                             input logic [ACC_W-1:0]  data);
    @(negedge clk);
    i_sa_valid       = '0;
    i_sa_valid[k]    = 1'b1;
    i_sa_waddr[k]    = addr;
    i_sa_data[k]     = data;
    @(posedge clk); #1;
    i_sa_valid = '0;
  endtask

  // Fill (drain) read from bank k
  task automatic do_fill_read(input int k, input logic [ADDR_W-1:0] addr);
    @(negedge clk);
    i_fill_ce    = '0;
    i_fill_ce[k] = 1'b1;
    i_fill_addr[k] = addr;
    @(posedge clk); #1;
    i_fill_ce = '0;
  endtask

  int               fail_count;
  logic [ACC_W-1:0] prev_rdata;

  initial begin
    fail_count        = 0;
    prev_rdata        = '0;
    rst_n             = 1'b0;
    i_sa_valid        = '0; i_sa_data   = '0; i_sa_waddr = '0;
    i_fill_ce         = '0; i_fill_addr = '0;
    i_compute_buf_idx = 1'b0;
    i_fill_buf_idx    = 1'b1;
    repeat(2) @(posedge clk); #1;
    rst_n = 1'b1;
    repeat(2) @(posedge clk); #1;

    // TC1: SA write isolation.
    // compute_buf_idx=0 → SA writes bufA, fill reads bufB.
    // Fill-read of bufB (never written) returns x → only check isolation after TC2.
    // Instead verify: after SA write, fill-read of same addr returns 0 (bufB not written).
    // We pre-load bufB by doing buf_idx=1 SA write then swap back.
    // Simpler: write bufB first via buf_idx=1, then swap to buf_idx=0 and verify isolation.
    i_compute_buf_idx = 1'b1;  // SA writes bufB
    do_sa_write(0, 4'd5, 32'hDEAD_0000);
    @(negedge clk); @(posedge clk); #1;  // one extra cycle to let rdata settle
    // Flip: compute_buf_idx=0 → fill now reads bufB (which has DEAD_0000)
    i_compute_buf_idx = 1'b0;
    do_fill_read(0, 4'd5);
    if (o_fill_rdata[0] !== 32'hDEAD_0000) begin
      $display("[FAIL] TC1 fill-reads-bufB: got %0h exp DEAD0000", o_fill_rdata[0]);
      fail_count++;
    end
    // Now SA write bufA (buf_idx=0) with different data; fill still reads bufB → unchanged.
    do_sa_write(0, 4'd5, 32'hBEEF_0000);
    do_fill_read(0, 4'd5);
    if (o_fill_rdata[0] !== 32'hDEAD_0000) begin
      $display("[FAIL] TC1 isolation after bufA write: got %0h exp DEAD0000", o_fill_rdata[0]);
      fail_count++;
    end

    // TC2: swap-read — flip to buf_idx=1; fill reads bufA (BEEF_0000).
    i_compute_buf_idx = 1'b1;
    do_fill_read(0, 4'd5);
    if (o_fill_rdata[0] !== 32'hBEEF_0000) begin
      $display("[FAIL] TC2 swap-read: got %0h exp BEEF0000", o_fill_rdata[0]);
      fail_count++;
    end

    // TC3: all-bank walk.
    // Write all N banks into bufB (compute_buf_idx=0 → SA→bufA; need buf_idx=1 → SA→bufB).
    i_compute_buf_idx = 1'b1;  // SA writes bufB
    for (int b = 0; b < N; b++)
      do_sa_write(b, 4'd8, 32'(32'hABC0_0000 | b));
    // Swap: compute_buf_idx=0 → fill reads bufB.
    i_compute_buf_idx = 1'b0;
    for (int b = 0; b < N; b++) begin
      do_fill_read(b, 4'd8);
      if (o_fill_rdata[b] !== 32'(32'hABC0_0000 | b)) begin
        $display("[FAIL] TC3 bank%0d: got %0h exp %0h",
                 b, o_fill_rdata[b], 32'(32'hABC0_0000 | b));
        fail_count++;
      end
    end

    // TC4: o_sa_ready must always be 1'b1 for all banks.
    if (o_sa_ready !== {N{1'b1}}) begin
      $display("[FAIL] TC4 o_sa_ready: got %0b exp all-1", o_sa_ready);
      fail_count++;
    end
    @(negedge clk); @(posedge clk); #1;
    if (o_sa_ready !== {N{1'b1}}) begin
      $display("[FAIL] TC4 o_sa_ready after cycle: got %0b exp all-1", o_sa_ready);
      fail_count++;
    end

    // TC5: fill CE gating — CE=0 must not update o_fill_rdata.
    do_fill_read(0, 4'd8);               // o_fill_rdata[0] = ABC0_0000
    prev_rdata = o_fill_rdata[0];
    @(negedge clk);
    i_fill_ce      = '0;                 // CE=0
    i_fill_addr[0] = 4'd0;              // different addr
    @(posedge clk); #1;
    if (o_fill_rdata[0] !== prev_rdata) begin
      $display("[FAIL] TC5 CE=0: was %0h now %0h", prev_rdata, o_fill_rdata[0]);
      fail_count++;
    end

    if (fail_count == 0)
      $display("[PASS] sram_out_bank_group: all 5 test cases PASS");
    else
      $display("[FAIL] sram_out_bank_group: %0d failure(s)", fail_count);

    if (fail_count != 0) $fatal(1, "sram_out_bank_group unit test FAILED");
    $finish;
  end

  initial begin
    #50000;
    $fatal(1, "TIMEOUT: sram_out_bank_group TB exceeded 50000 time units");
  end
endmodule
