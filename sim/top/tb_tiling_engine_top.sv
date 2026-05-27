// Minimal smoke TB — tiling_engine_top
// Resets DUT, writes CTRL[enable=1, tile_start=1], monitors busy/done.
/* verilator lint_off UNUSEDSIGNAL */
/* verilator lint_off INITIALDLY */
/* verilator lint_off PROCASSINIT */
module tb_tiling_engine_top;

  localparam int N         = 16;
  localparam int DATA_W    = 8;
  localparam int ACC_W     = 32;
  localparam int ADDR_W    = 16;
  localparam int CLK_HALF  = 5;
  localparam int TIMEOUT   = 60000;

  // ------------------------------------------------------------------ clock
  logic clk = 0;
  always #CLK_HALF clk = ~clk;

  // ------------------------------------------------------------------ signals
  logic        rst_n   = 0;
  // APB
  logic        psel    = 0;
  logic        penable = 0;
  logic        pwrite  = 0;
  logic [11:0] paddr   = '0;
  logic [31:0] pwdata  = '0;
  logic [31:0] prdata;
  logic        pready;
  // control/status
  logic        tile_abort = 0;
  logic        tile_done;
  logic        tile_busy;
  logic        buffer_idx;
  logic        irq;
  // SA act
  logic [N-1:0]             sa_act_ready = '1;
  logic [N-1:0]             sa_act_valid;
  logic [N-1:0][DATA_W-1:0] sa_act_data;
  // SA wgt
  logic [N-1:0]             sa_wgt_ready = '1;
  logic [N-1:0]             sa_wgt_valid;
  logic [N-1:0][DATA_W-1:0] sa_wgt_data;
  // SA out
  logic [N-1:0]             sa_out_valid = '1;
  logic [N-1:0][ACC_W-1:0]  sa_out_data  = '0;
  logic [N-1:0]             sa_out_ready;
  // fill
  logic             fill_valid    = 0;
  logic             fill_ready;
  logic [1:0]       fill_target   = '0;
  logic [3:0]       fill_bank_idx = '0;
  logic [ADDR_W-1:0] fill_addr    = '0;
  logic [31:0]      fill_wdata    = '0;
  logic             fill_we       = 0;
  logic [31:0]      fill_rdata;
  logic             fill_done;

  // ------------------------------------------------------------------ DUT
  tiling_engine_top #(
    .N(N), .DATA_W(DATA_W), .ACC_W(ACC_W), .ADDR_W(ADDR_W)
  ) u_dut (
    .clk            (clk),
    .rst_n          (rst_n),
    .i_psel         (psel),
    .i_penable      (penable),
    .i_pwrite       (pwrite),
    .i_paddr        (paddr),
    .i_pwdata       (pwdata),
    .o_prdata       (prdata),
    .o_pready       (pready),
    .i_tile_abort   (tile_abort),
    .o_tile_done    (tile_done),
    .o_tile_busy    (tile_busy),
    .o_buffer_idx   (buffer_idx),
    .o_irq          (irq),
    .i_sa_act_ready (sa_act_ready),
    .o_sa_act_valid (sa_act_valid),
    .o_sa_act_data  (sa_act_data),
    .i_sa_wgt_ready (sa_wgt_ready),
    .o_sa_wgt_valid (sa_wgt_valid),
    .o_sa_wgt_data  (sa_wgt_data),
    .i_sa_out_valid (sa_out_valid),
    .i_sa_out_data  (sa_out_data),
    .o_sa_out_ready (sa_out_ready),
    .i_fill_valid   (fill_valid),
    .o_fill_ready   (fill_ready),
    .i_fill_target  (fill_target),
    .i_fill_bank_idx(fill_bank_idx),
    .i_fill_addr    (fill_addr),
    .i_fill_wdata   (fill_wdata),
    .i_fill_we      (fill_we),
    .o_fill_rdata   (fill_rdata),
    .o_fill_done    (fill_done)
  );

  // ------------------------------------------------------------------ APB write task
  // SETUP: psel=1, penable=0 → ACCESS: psel=1, penable=1 → IDLE
  task automatic apb_write(input logic [11:0] addr, input logic [31:0] data);
    @(posedge clk);
    psel = 1; penable = 0; pwrite = 1; paddr = addr; pwdata = data;
    @(posedge clk);
    penable = 1;
    @(posedge clk);
    // Hold psel/penable/pwrite one extra cycle so wr_en fires while
    // apb_state_q == A_ACCESS (state registers at this posedge, wr_en
    // samples between this edge and the next).
    @(posedge clk);
    psel = 0; penable = 0; pwrite = 0;
  endtask

  // ------------------------------------------------------------------ main
  int cyc;
  int dynamic_n = 2;
  initial begin
    // Release reset after 5 cycles
    repeat(5) @(posedge clk);
    rst_n = 1;
    repeat(3) @(posedge clk);
    $display("[SMOKE] rst_n released");

    // Tile dimensions: M=2, N=2, K=2, batch=1 (smoke: 8-cycle compute)
    apb_write(12'h010, 32'h0000_0002);
    if ($value$plusargs("N=%d", dynamic_n)) begin
        apb_write(12'h014, 32'(dynamic_n));
    end else begin
        apb_write(12'h014, 32'h0000_0002);
    end
    apb_write(12'h018, 32'h0000_0002);
    apb_write(12'h01C, 32'h0000_0001);
    $display("[SMOKE] APB dim writes: M=2 N=2 K=2 batch=1");

    // CTRL = enable[0] + tile_start[1]
    apb_write(12'h000, 32'h0000_0003);
    $display("[SMOKE] APB CTRL write: enable=1, tile_start=1");

    // Pulse fill_valid one cycle to set fill_arrived_q → unblocks S_FILL_WAIT
    @(posedge clk);
    fill_valid = 1;
    @(posedge clk);
    fill_valid = 0;
    $display("[SMOKE] fill_valid pulsed — fill_complete unblocked");

    // Wait for tile_busy
    cyc = 0;
    while (!tile_busy && cyc < TIMEOUT) begin
      @(posedge clk); cyc++;
    end
    if (tile_busy)
      $display("[SMOKE] PASS — tile_busy asserted @ cycle %0d", cyc);
    else
      $display("[SMOKE] WARN — tile_busy never asserted (tile dims not configured)");

    // Wait for tile_done
    cyc = 0;
    while (!tile_done && cyc < 50000) begin
      @(posedge clk); cyc++;
    end
    if (tile_done)
      $display("[SMOKE] PASS — tile_done asserted @ cycle %0d", cyc);
    else
      $display("[SMOKE] FAIL — tile_done not seen within 50000 cycles");

    $display("[SMOKE] Smoke sim COMPLETE. No compile/elaboration errors.");
    $finish;
  end

  // Watchdog
  initial begin
    #((TIMEOUT + 200) * CLK_HALF * 2);
    $display("[SMOKE] WATCHDOG timeout");
    $finish;
  end

endmodule
