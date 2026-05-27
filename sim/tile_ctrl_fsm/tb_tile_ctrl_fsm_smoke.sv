// tb_tile_ctrl_fsm_smoke.sv — Tier 1 smoke test for tile_ctrl_fsm.
// Checks: reset, full happy-path S_IDLE→CONFIGURE→FILL_WAIT→COMPUTE→DRAIN→DONE,
//         abort mid-tile, o_tile_done / o_irq pulse, buffer_toggle_pulse.

`timescale 1ns/1ps

module tb_tile_ctrl_fsm_smoke;

  logic clk; initial clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic       i_enable        = 0;
  logic       i_tile_start    = 0;
  logic       i_tile_abort    = 0;
  logic [1:0] i_mode_select   = 0;
  logic       i_fill_complete = 0;
  logic       i_agu_last_addr = 0;
  logic [1:0] i_skew_empty    = 0;
  logic       i_sa_ready_any  = 1;

  logic       o_tile_busy;
  logic       o_tile_done;
  logic       o_irq;
  logic       o_agu_tile_start;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [1:0] o_agu_mode;
  /* verilator lint_on UNUSEDSIGNAL */
  logic       o_skew_drain_req;
  logic       o_buffer_toggle_pulse;

  tile_ctrl_fsm #(.N(16)) dut (
      .clk                   (clk),
      .rst_n                 (rst_n),
      .i_enable              (i_enable),
      .i_tile_start          (i_tile_start),
      .i_tile_abort          (i_tile_abort),
      .i_mode_select         (i_mode_select),
      .i_fill_complete       (i_fill_complete),
      .i_agu_last_addr       (i_agu_last_addr),
      .i_skew_empty          (i_skew_empty),
      .i_sa_ready_any        (i_sa_ready_any),
      .o_tile_busy           (o_tile_busy),
      .o_tile_done           (o_tile_done),
      .o_irq                 (o_irq),
      .o_agu_tile_start      (o_agu_tile_start),
      .o_agu_mode            (o_agu_mode),
      .o_skew_drain_req      (o_skew_drain_req),
      .o_buffer_toggle_pulse (o_buffer_toggle_pulse)
  );

  task tick(input int n = 1);
    repeat(n) @(posedge clk); #1;
  endtask

  task do_reset();
    rst_n = 0; i_enable = 0; i_tile_start = 0; i_tile_abort = 0;
    i_fill_complete = 0; i_agu_last_addr = 0; i_skew_empty = 0;
    tick(4);
    rst_n = 1;
    tick(2);
  endtask

  // TC-FSM-001: Reset state
  task tc_reset();
    do_reset();
    if (o_tile_busy !== 0)
      $fatal(1, "TC-FSM-001 FAIL: tile_busy not 0 after reset");
    if (o_tile_done !== 0)
      $fatal(1, "TC-FSM-001 FAIL: tile_done not 0 after reset");
    $display("TC-FSM-001 PASS: reset state correct");
  endtask

  // TC-FSM-002: Happy path — full tile lifecycle
  task tc_happy_path();
    do_reset();
    i_enable = 1;
    i_mode_select = 2'b00;

    // S_IDLE → S_CONFIGURE on tile_start
    i_tile_start = 1;
    tick(1);
    i_tile_start = 0;

    // Should be in S_CONFIGURE → o_agu_tile_start asserted combinationally
    if (!o_agu_tile_start)
      $fatal(1, "TC-FSM-002 FAIL: agu_tile_start not asserted in S_CONFIGURE");
    if (!o_tile_busy)
      $fatal(1, "TC-FSM-002 FAIL: tile_busy not asserted after start");
    $display("TC-FSM-002 PASS: S_CONFIGURE entered, agu_tile_start asserted");

    // S_CONFIGURE → S_FILL_WAIT (next cycle)
    tick(1);
    // Now in S_FILL_WAIT — agu_tile_start should deassert
    if (o_agu_tile_start)
      $fatal(1, "TC-FSM-002 FAIL: agu_tile_start still asserted in S_FILL_WAIT");

    // Assert fill_complete → S_COMPUTE
    i_fill_complete = 1;
    tick(1);
    i_fill_complete = 0;
    $display("TC-FSM-002 PASS: S_FILL_WAIT → S_COMPUTE transition");

    // S_COMPUTE: assert skew_drain_req should be 0
    if (o_skew_drain_req)
      $fatal(1, "TC-FSM-002 FAIL: skew_drain_req in S_COMPUTE");

    // Assert agu_last_addr → S_DRAIN
    i_agu_last_addr = 1;
    tick(1);
    i_agu_last_addr = 0;

    if (!o_skew_drain_req)
      $fatal(1, "TC-FSM-002 FAIL: skew_drain_req not asserted in S_DRAIN");
    $display("TC-FSM-002 PASS: S_COMPUTE → S_DRAIN, skew_drain_req asserted");

    // Wait drain counter + assert skew_empty
    // drain_counter = 2*N+15 = 47; run 50 cycles then assert skew_empty
    tick(50);
    i_skew_empty = 2'b11;
    tick(1);

    // Should be in S_DONE → tile_done asserted
    if (!o_tile_done)
      $fatal(1, "TC-FSM-002 FAIL: tile_done not asserted in S_DONE");
    if (!o_irq)
      $fatal(1, "TC-FSM-002 FAIL: irq not asserted in S_DONE");
    if (!o_buffer_toggle_pulse)
      $fatal(1, "TC-FSM-002 FAIL: buffer_toggle_pulse not asserted in S_DONE");
    $display("TC-FSM-002 PASS: S_DONE — tile_done, irq, buffer_toggle_pulse asserted");

    // S_DONE → S_IDLE (next cycle)
    tick(1);
    i_skew_empty = 0;
    if (o_tile_done)
      $fatal(1, "TC-FSM-002 FAIL: tile_done still asserted after S_DONE");
    if (o_tile_busy)
      $fatal(1, "TC-FSM-002 FAIL: tile_busy still asserted after S_DONE");
    $display("TC-FSM-002 PASS: S_IDLE re-entered after S_DONE");
  endtask

  // TC-FSM-003: Abort mid-compute
  task tc_abort();
    do_reset();
    i_enable = 1;

    // Start tile, reach S_COMPUTE
    i_tile_start = 1; tick(1); i_tile_start = 0;
    tick(1);  // S_FILL_WAIT
    i_fill_complete = 1; tick(1); i_fill_complete = 0;  // S_COMPUTE

    // Mid-compute abort
    i_tile_abort = 1;
    tick(1);
    i_tile_abort = 0;

    // Wait S_ABORT timer (5 cycles)
    tick(6);
    if (o_tile_busy)
      $fatal(1, "TC-FSM-003 FAIL: tile_busy not cleared after abort");
    $display("TC-FSM-003 PASS: Abort mid-compute returns to IDLE");
  endtask

  initial begin
    tc_reset();
    tc_happy_path();
    tc_abort();
    $display("=== FSM SMOKE: ALL PASS ===");
    $finish;
  end

  initial begin
    #200000;
    $fatal(1, "WATCHDOG: FSM smoke timed out");
  end

endmodule
