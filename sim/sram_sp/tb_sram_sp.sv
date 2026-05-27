// tb_sram_sp.sv — Unit test: sram_sp behavioral wrapper.
// Tests: write-then-read, CE gating, WE polarity, boundary addresses.
// Run: make sim TOP=tb_sram_sp TB=sim/sram_sp/tb_sram_sp.sv FILELIST=rtl/filelist_sram_sp.f

module tb_sram_sp;
  localparam int DEPTH  = 16;
  localparam int WIDTH  = 8;
  localparam int ADDR_W = $clog2(DEPTH);

  logic                   clk;
  logic                   i_ce;
  logic                   i_we;
  logic [ADDR_W-1:0]      i_addr;
  logic [WIDTH-1:0]       i_wdata;
  logic [WIDTH-1:0]       o_rdata;

  sram_sp #(.DEPTH(DEPTH), .WIDTH(WIDTH)) dut (
      .clk    (clk),
      .i_ce   (i_ce),
      .i_we   (i_we),
      .i_addr (i_addr),
      .i_wdata(i_wdata),
      .o_rdata(o_rdata)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  // Task: single write
  task automatic do_write(input logic [ADDR_W-1:0] addr, input logic [WIDTH-1:0] data);
    @(negedge clk);
    i_ce = 1'b1; i_we = 1'b1; i_addr = addr; i_wdata = data;
    @(posedge clk); #1;
    i_ce = 1'b0; i_we = 1'b0;
  endtask

  // Task: single read — returns o_rdata 1 cycle later
  task automatic do_read(input logic [ADDR_W-1:0] addr);
    @(negedge clk);
    i_ce = 1'b1; i_we = 1'b0; i_addr = addr; i_wdata = '0;
    @(posedge clk); #1;
    i_ce = 1'b0;
  endtask

  int fail_count;

  initial begin
    fail_count = 0;
    i_ce = '0; i_we = '0; i_addr = '0; i_wdata = '0;
    repeat(2) @(posedge clk); #1;

    // TC1: Write-then-read basic
    do_write(4'd0,  8'hA5);
    do_write(4'd1,  8'h3C);
    do_write(4'd15, 8'hFF);

    do_read(4'd0);
    if (o_rdata !== 8'hA5) begin $display("[FAIL] TC1a addr=0 got %0h exp A5", o_rdata); fail_count++; end

    do_read(4'd1);
    if (o_rdata !== 8'h3C) begin $display("[FAIL] TC1b addr=1 got %0h exp 3C", o_rdata); fail_count++; end

    do_read(4'd15);
    if (o_rdata !== 8'hFF) begin $display("[FAIL] TC1c addr=15 got %0h exp FF", o_rdata); fail_count++; end

    // TC2: CE gating — CE=0 must not update o_rdata
    @(negedge clk);
    i_ce = 1'b0; i_we = 1'b0; i_addr = 4'd0; i_wdata = '0;
    @(posedge clk); #1;
    // o_rdata should retain previous value (8'hFF from last read)
    if (o_rdata !== 8'hFF) begin $display("[FAIL] TC2 CE=0 rdata changed: got %0h exp FF", o_rdata); fail_count++; end

    // TC3: BVA — zero data, max data, alternating pattern
    do_write(4'd7, 8'h00);
    do_read(4'd7);
    if (o_rdata !== 8'h00) begin $display("[FAIL] TC3a data=0x00 got %0h", o_rdata); fail_count++; end

    do_write(4'd8, 8'hFF);
    do_read(4'd8);
    if (o_rdata !== 8'hFF) begin $display("[FAIL] TC3b data=0xFF got %0h", o_rdata); fail_count++; end

    do_write(4'd3, 8'h5A);
    do_read(4'd3);
    if (o_rdata !== 8'h5A) begin $display("[FAIL] TC3c data=0x5A got %0h", o_rdata); fail_count++; end

    // TC4: Overwrite — previous value must not persist
    do_write(4'd5, 8'hDE);
    do_write(4'd5, 8'h42);
    do_read(4'd5);
    if (o_rdata !== 8'h42) begin $display("[FAIL] TC4 overwrite got %0h exp 42", o_rdata); fail_count++; end

    // Result
    if (fail_count == 0)
      $display("[PASS] sram_sp: all 4 test cases PASS");
    else
      $display("[FAIL] sram_sp: %0d failure(s)", fail_count);

    if (fail_count != 0) $fatal(1, "sram_sp unit test FAILED");
    $finish;
  end

  // Timeout watchdog
  initial begin
    #10000;
    $fatal(1, "TIMEOUT: sram_sp TB exceeded 10000 time units");
  end

endmodule
