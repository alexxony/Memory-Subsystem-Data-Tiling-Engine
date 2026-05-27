// tb_buffer_toggle_smoke.sv — Tier 1 smoke for buffer_toggle.
// Checks: reset values (compute=0, fill=1), toggle on pulse, independence.

`timescale 1ns/1ps

module tb_buffer_toggle_smoke;

  logic clk; initial clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic i_compute_toggle = 0;
  logic i_fill_done      = 0;
  logic o_compute_buf_idx;
  logic o_fill_buf_idx;

  buffer_toggle dut (
      .clk               (clk),
      .rst_n             (rst_n),
      .i_compute_toggle  (i_compute_toggle),
      .i_fill_done       (i_fill_done),
      .o_compute_buf_idx (o_compute_buf_idx),
      .o_fill_buf_idx    (o_fill_buf_idx)
  );

  task tick(input int n = 1);
    repeat(n) @(posedge clk); #1;
  endtask

  initial begin
    // Reset
    rst_n = 0;
    tick(4);
    rst_n = 1;
    tick(2);

    // TC-BT-001: Reset values
    if (o_compute_buf_idx !== 1'b0)
      $fatal(1, "TC-BT-001 FAIL: compute_buf_idx reset value wrong (exp 0, got %0b)", o_compute_buf_idx);
    if (o_fill_buf_idx !== 1'b1)
      $fatal(1, "TC-BT-001 FAIL: fill_buf_idx reset value wrong (exp 1, got %0b)", o_fill_buf_idx);
    $display("TC-BT-001 PASS: reset values compute=0, fill=1");

    // TC-BT-002: compute_toggle flips compute only
    i_compute_toggle = 1;
    tick(1);
    i_compute_toggle = 0;
    if (o_compute_buf_idx !== 1'b1)
      $fatal(1, "TC-BT-002 FAIL: compute_buf_idx didn't toggle (exp 1, got %0b)", o_compute_buf_idx);
    if (o_fill_buf_idx !== 1'b1)
      $fatal(1, "TC-BT-002 FAIL: fill_buf_idx changed on compute_toggle");
    $display("TC-BT-002 PASS: compute_toggle flips compute only");

    // TC-BT-003: fill_done flips fill only
    i_fill_done = 1;
    tick(1);
    i_fill_done = 0;
    if (o_fill_buf_idx !== 1'b0)
      $fatal(1, "TC-BT-003 FAIL: fill_buf_idx didn't toggle (exp 0, got %0b)", o_fill_buf_idx);
    if (o_compute_buf_idx !== 1'b1)
      $fatal(1, "TC-BT-003 FAIL: compute_buf_idx changed on fill_done");
    $display("TC-BT-003 PASS: fill_done flips fill only");

    // TC-BT-004: Both toggle simultaneously
    i_compute_toggle = 1;
    i_fill_done = 1;
    tick(1);
    i_compute_toggle = 0;
    i_fill_done = 0;
    // compute: 1→0, fill: 0→1
    if (o_compute_buf_idx !== 1'b0)
      $fatal(1, "TC-BT-004 FAIL: compute wrong after dual toggle");
    if (o_fill_buf_idx !== 1'b1)
      $fatal(1, "TC-BT-004 FAIL: fill wrong after dual toggle");
    $display("TC-BT-004 PASS: simultaneous toggle correct");

    $display("=== BUFFER_TOGGLE SMOKE: ALL PASS ===");
    $finish;
  end

  initial begin #10000; $fatal(1, "WATCHDOG: buffer_toggle smoke timed out"); end

endmodule
