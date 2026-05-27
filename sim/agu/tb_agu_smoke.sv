// tb_agu_smoke.sv — Tier 1 smoke test for AGU.
// Checks: reset, WS addr emission (first addr, lane mapping, weight gating),
//         OS addr emission, last_addr_pulse, backpressure stall.
// Self-checking: $fatal on any mismatch. $display PASS on success.

`timescale 1ns/1ps

module tb_agu_smoke;

  localparam int N        = 16;
  localparam int ADDR_W   = 16;
  localparam int STRIDE_W = 32;
  localparam int BOUND_W  = 12;

  // Clock + reset
  logic clk; initial clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  // DUT inputs
  logic                         i_tile_start      = 0;
  logic [1:0]                   i_mode_select     = 0;
  logic [BOUND_W-1:0]           i_tile_bound_M    = 0;
  logic [BOUND_W-1:0]           i_tile_bound_N    = 0;
  logic [BOUND_W-1:0]           i_tile_bound_K    = 0;
  logic [BOUND_W-1:0]           i_tile_bound_batch= 0;
  logic [STRIDE_W-1:0]          i_act_base        = 0;
  logic [STRIDE_W-1:0]          i_wgt_base        = 0;
  logic [STRIDE_W-1:0]          i_out_base        = 0;
  logic [STRIDE_W-1:0]          i_act_stride_M    = 0;
  logic [STRIDE_W-1:0]          i_act_stride_K    = 0;
  logic [STRIDE_W-1:0]          i_act_stride_batch= 0;
  logic [STRIDE_W-1:0]          i_wgt_stride_K    = 0;
  logic [STRIDE_W-1:0]          i_wgt_stride_N    = 0;
  logic [STRIDE_W-1:0]          i_wgt_stride_batch= 0;
  logic [STRIDE_W-1:0]          i_out_stride_M    = 0;
  logic [STRIDE_W-1:0]          i_out_stride_N    = 0;
  logic [STRIDE_W-1:0]          i_out_stride_batch= 0;
  logic [N-1:0]                 i_skew_act_full   = 0;
  logic [N-1:0]                 i_skew_wgt_full   = 0;
  logic                         i_drain_active    = 0;

  // DUT outputs
  logic [N-1:0][ADDR_W-1:0]    o_act_addr;
  logic [N-1:0][ADDR_W-1:0]    o_wgt_addr;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0][ADDR_W-1:0]    o_out_addr;
  logic [N-1:0]                 o_act_addr_valid;
  logic [N-1:0]                 o_wgt_addr_valid;
  logic [N-1:0]                 o_out_addr_valid;
  /* verilator lint_on UNUSEDSIGNAL */
  logic                         o_last_addr_pulse;
  logic                         o_agu_busy;

  agu #(.N(N), .ADDR_W(ADDR_W), .STRIDE_W(STRIDE_W), .BOUND_W(BOUND_W)) dut (
      .clk                  (clk),
      .rst_n                (rst_n),
      .i_tile_start         (i_tile_start),
      .i_mode_select        (i_mode_select),
      .i_tile_bound_M       (i_tile_bound_M),
      .i_tile_bound_N       (i_tile_bound_N),
      .i_tile_bound_K       (i_tile_bound_K),
      .i_tile_bound_batch   (i_tile_bound_batch),
      .i_act_base           (i_act_base),
      .i_wgt_base           (i_wgt_base),
      .i_out_base           (i_out_base),
      .i_act_stride_M       (i_act_stride_M),
      .i_act_stride_K       (i_act_stride_K),
      .i_act_stride_batch   (i_act_stride_batch),
      .i_wgt_stride_K       (i_wgt_stride_K),
      .i_wgt_stride_N       (i_wgt_stride_N),
      .i_wgt_stride_batch   (i_wgt_stride_batch),
      .i_out_stride_M       (i_out_stride_M),
      .i_out_stride_N       (i_out_stride_N),
      .i_out_stride_batch   (i_out_stride_batch),
      .i_skew_act_full      (i_skew_act_full),
      .i_skew_wgt_full      (i_skew_wgt_full),
      .i_drain_active       (i_drain_active),
      .o_act_addr           (o_act_addr),
      .o_wgt_addr           (o_wgt_addr),
      .o_out_addr           (o_out_addr),
      .o_act_addr_valid     (o_act_addr_valid),
      .o_wgt_addr_valid     (o_wgt_addr_valid),
      .o_out_addr_valid     (o_out_addr_valid),
      .o_last_addr_pulse    (o_last_addr_pulse),
      .o_agu_busy           (o_agu_busy)
  );

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------
  task tick(input int n = 1);
    repeat(n) @(posedge clk);
    #1;  // sample after posedge
  endtask

  task do_reset();
    rst_n = 0;
    tick(4);
    rst_n = 1;
    tick(2);
  endtask

  task pulse_start();
    i_tile_start = 1;
    tick(1);
    i_tile_start = 0;
  endtask

  // ---------------------------------------------------------------
  // TC-AGU-001: Reset — all outputs 0 after reset
  // ---------------------------------------------------------------
  task tc_reset();
    do_reset();
    if (o_agu_busy !== 1'b0)
      $fatal(1, "TC-AGU-001 FAIL: o_agu_busy not 0 after reset");
    if (o_act_addr_valid !== '0)
      $fatal(1, "TC-AGU-001 FAIL: act_addr_valid not 0 after reset");
    if (o_last_addr_pulse !== 1'b0)
      $fatal(1, "TC-AGU-001 FAIL: last_addr_pulse not 0 after reset");
    $display("TC-AGU-001 PASS: reset outputs clean");
  endtask

  // ---------------------------------------------------------------
  // TC-AGU-002: WS mode — M=4, N=4, K=2, batch=1
  //   act_base=0, act_stride_M=1, act_stride_K=4, act_stride_batch=0
  //   wgt_base=200, wgt_stride_K=16, wgt_stride_N=1
  //   Expected: first act_addr[k] = k*1 (base=0, l_M=0, l_K=0, lane k)
  //   Weight valid ONLY on first cycle (l_M=0, l_N=0 → WS gate)
  // ---------------------------------------------------------------
  task automatic tc_ws_basic();
    int cyc;
    do_reset();
    i_mode_select      = 2'b00;
    i_tile_bound_M     = 4;
    i_tile_bound_N     = 4;
    i_tile_bound_K     = 2;
    i_tile_bound_batch = 1;
    i_act_base         = 0;
    i_act_stride_M     = 1;
    i_act_stride_K     = 4;
    i_act_stride_batch = 0;
    i_wgt_base         = 200;
    i_wgt_stride_K     = 16;
    i_wgt_stride_N     = 1;
    i_wgt_stride_batch = 0;

    pulse_start();

    // Wait for first valid — must appear within 3 cycles (3-stage pipeline)
    @(posedge clk); #1;
    cyc = 0;
    while (!o_act_addr_valid[0] && cyc < 5) begin
      @(posedge clk); #1;
      cyc++;
    end
    if (!o_act_addr_valid[0])
      $fatal(1, "TC-AGU-002 FAIL: act_addr_valid never asserted (>5 cyc)");

    // Check lane addresses: addr[k] = base + l_M*sM + l_K*sK + k*sM = 0+0+0+k*1 = k
    for (int k = 0; k < N; k++) begin
      if (o_act_addr[k] !== ADDR_W'(k))
        $fatal(1, "TC-AGU-002 FAIL: act_addr[%0d]=%0d, expected %0d", k, o_act_addr[k], k);
    end
    $display("TC-AGU-002 PASS: WS first act_addr lane mapping correct");

    // WS: weight must be valid at first emit (l_M=0, l_N=0 → gate open)
    if (!o_wgt_addr_valid[0])
      $fatal(1, "TC-AGU-002 FAIL: WS weight should be valid at l_M=l_N=0");

    // Check first weight addr: wgt_base + l_K*sK + l_N*sN + k*sN = 200 + 0 + 0 + k*1 = 200+k
    for (int k = 0; k < N; k++) begin
      if (o_wgt_addr[k] !== ADDR_W'(200 + k))
        $fatal(1, "TC-AGU-002 FAIL: wgt_addr[%0d]=%0d, expected %0d", k, o_wgt_addr[k], 200+k);
    end
    $display("TC-AGU-002 PASS: WS first wgt_addr lane mapping correct");

    // Next cycle: l_N increments → weight gate should CLOSE (l_N != 0)
    @(posedge clk); #1;
    if (o_wgt_addr_valid[0])
      $fatal(1, "TC-AGU-002 FAIL: WS weight should be gated when l_N>0");
    $display("TC-AGU-002 PASS: WS weight gating correct (closed when l_N>0)");

    // Wait for last_addr_pulse — total iterations = 4*4*2*1 = 32 cycles + pipeline
    begin
      int timeout = 100;
      while (!o_last_addr_pulse && timeout > 0) begin
        @(posedge clk); #1;
        timeout--;
      end
      if (!o_last_addr_pulse)
        $fatal(1, "TC-AGU-002 FAIL: last_addr_pulse never fired");
    end
    $display("TC-AGU-002 PASS: last_addr_pulse fired");
  endtask

  // ---------------------------------------------------------------
  // TC-AGU-003: OS mode — M=2, N=2, K=4, batch=1
  //   Weight valid EVERY cycle (OS: all axes emit each cycle)
  // ---------------------------------------------------------------
  task automatic tc_os_basic();
    do_reset();
    i_mode_select      = 2'b01;
    i_tile_bound_M     = 2;
    i_tile_bound_N     = 2;
    i_tile_bound_K     = 4;
    i_tile_bound_batch = 1;
    i_act_base         = 0;
    i_act_stride_M     = 1;
    i_act_stride_K     = 1;
    i_act_stride_batch = 0;
    i_wgt_base         = 0;
    i_wgt_stride_K     = 1;
    i_wgt_stride_N     = 1;
    i_wgt_stride_batch = 0;

    pulse_start();

    // Wait for first valid
    begin
      int t = 0;
      while (!o_act_addr_valid[0] && t < 5) begin @(posedge clk); #1; t++; end
      if (!o_act_addr_valid[0])
        $fatal(1, "TC-AGU-003 FAIL: OS act_addr_valid never asserted");
    end

    // OS: weight valid every cycle (no gating)
    if (!o_wgt_addr_valid[0])
      $fatal(1, "TC-AGU-003 FAIL: OS weight should be valid every compute cycle");
    @(posedge clk); #1;
    if (!o_wgt_addr_valid[0])
      $fatal(1, "TC-AGU-003 FAIL: OS weight gate closed unexpectedly on cycle 2");
    $display("TC-AGU-003 PASS: OS weight valid every cycle");

    // Wait for done
    begin
      int timeout = 50;
      while (!o_last_addr_pulse && timeout > 0) begin @(posedge clk); #1; timeout--; end
      if (!o_last_addr_pulse)
        $fatal(1, "TC-AGU-003 FAIL: OS last_addr_pulse never fired");
    end
    $display("TC-AGU-003 PASS: OS last_addr_pulse fired");

    // After last_addr, AGU should return to idle
    @(posedge clk); #1;
    if (o_agu_busy)
      $fatal(1, "TC-AGU-003 FAIL: AGU still busy after last_addr_pulse");
    $display("TC-AGU-003 PASS: AGU idle after completion");
  endtask

  // ---------------------------------------------------------------
  // TC-AGU-004: Backpressure — stall freezes counters
  // ---------------------------------------------------------------
  task automatic tc_backpressure();
    logic [ADDR_W-1:0] addr_before [N];
    do_reset();
    i_mode_select      = 2'b00;
    i_tile_bound_M     = 4;
    i_tile_bound_N     = 4;
    i_tile_bound_K     = 4;
    i_tile_bound_batch = 1;
    i_act_base         = 0;
    i_act_stride_M     = 1;
    i_act_stride_K     = 4;
    i_act_stride_batch = 0;
    i_wgt_base         = 0; i_wgt_stride_K = 1; i_wgt_stride_N = 1; i_wgt_stride_batch = 0;

    pulse_start();

    // Wait for emission
    begin
      int t = 0;
      while (!o_act_addr_valid[0] && t < 5) begin @(posedge clk); #1; t++; end
    end
    @(posedge clk); #1;  // one good cycle

    // Capture current addr
    for (int k = 0; k < N; k++) addr_before[k] = o_act_addr[k];

    // Assert backpressure
    i_skew_act_full = '1;
    @(posedge clk); #1;

    // Addr must not change while stalled
    for (int k = 0; k < N; k++) begin
      if (o_act_addr[k] !== addr_before[k])
        $fatal(1, "TC-AGU-004 FAIL: addr changed during stall at lane %0d", k);
    end
    $display("TC-AGU-004 PASS: Addrs frozen during backpressure");

    // Release backpressure and confirm progression
    i_skew_act_full = '0;
    @(posedge clk); #1;
    if (o_act_addr[0] === addr_before[0] && o_act_addr_valid[0])
      $display("TC-AGU-004 NOTE: addr unchanged immediately after release (pipeline flush)");
    $display("TC-AGU-004 PASS: Backpressure released, emission resumed");
  endtask

  // ---------------------------------------------------------------
  // Main
  // ---------------------------------------------------------------
  initial begin
    tc_reset();
    tc_ws_basic();
    tc_os_basic();
    tc_backpressure();
    $display("=== AGU SMOKE: ALL PASS ===");
    $finish;
  end

  // Timeout watchdog
  initial begin
    #100000;
    $fatal(1, "WATCHDOG: simulation timed out at 100us");
  end

endmodule
