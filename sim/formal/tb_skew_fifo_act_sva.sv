// tb_skew_fifo_act_sva.sv — SVA driver TB for skew_fifo_act formal property set.
// Engine: Verilator concurrent-assertion simulation (this oss-cad-suite yosys is built
// WITHOUT Verific, so its native frontend silently drops assert/cover → SymbiYosys
// would yield VACUOUS pass. Verilator fully supports concurrent SVA + bind, so we use
// it as the property-checking engine via constrained-random + directed stimulus.)
//
// The bound module skew_fifo_act_sva carries P1 (data-hold-when-full), P2 (pop-advance
// gate), P3 (no-overflow), P4 (no-underflow) and anti-vacuity covers. This TB drives
// the DUT to (a) hit every cover (proving antecedents reachable → non-vacuous) and
// (b) stress the full/skid/pop-gate paths so any property violation fires $error.
//
// Run: verilator --binary -sv --assert --top-module tb_skew_fifo_act_sva \
//        rtl/skew_fifo_act/skew_fifo_act.sv sim/formal/skew_fifo_act_sva.sv \
//        sim/formal/tb_skew_fifo_act_sva.sv --Mdir /tmp/te_build_p5 -o Vtb_sva

`timescale 1ns/1ps
module tb_skew_fifo_act_sva;

  localparam int N      = 4;   // row 0 passthrough + rows 1..3 (depths 1,2,3)
  localparam int DATA_W = 8;

  logic                       clk;
  logic                       rst_n;
  logic [N-1:0]               i_push_valid;
  logic [N-1:0][DATA_W-1:0]   i_push_data;
  logic [N-1:0]               i_pop_ready;
  logic                       i_drain_req;
  logic [N-1:0]               o_push_ready;
  logic [N-1:0]               o_pop_valid;
  logic [N-1:0][DATA_W-1:0]   o_pop_data;
  logic                       o_skew_empty;
  logic [N-1:0]               o_skew_full;

  // DUT — bind file auto-attaches skew_fifo_act_sva (concurrent SVA checker).
  skew_fifo_act #(.N(N), .DATA_W(DATA_W)) u_dut (
      .clk          (clk),
      .rst_n        (rst_n),
      .i_push_valid (i_push_valid),
      .i_push_data  (i_push_data),
      .i_pop_ready  (i_pop_ready),
      .i_drain_req  (i_drain_req),
      .o_push_ready (o_push_ready),
      .o_pop_valid  (o_pop_valid),
      .o_pop_data   (o_pop_data),
      .o_skew_empty (o_skew_empty),
      .o_skew_full  (o_skew_full)
  );

  // Clock.
  initial clk = 1'b0;
  always #5 clk = ~clk;

  // ---- Cover-hit tracking: mirror the bound covers so we can confirm reachability ----
  // (Verilator does not aggregate `cover property` counts in a simple printable form;
  //  we replicate the three cover antecedents here as TB-side counters.)
  int unsigned hit_full_push_nopop [N];
  int unsigned hit_popready_low_tv [N];
  int unsigned hit_skid_capture    [N];
  logic [N-1:0] skid_vld_prev;

  always_ff @(posedge clk) begin
    if (rst_n) begin
      for (int r = 1; r < N; r++) begin
        // chain full (occ==depth) + push + no pop  → P1 antecedent
        if ((u_dut.occupancy_q[r] == r[$clog2(N+1)-1:0])
            && i_push_valid[r] && !u_dut.pop_en[r])
          hit_full_push_nopop[r]++;
        // pop_ready low while tail valid → P2 antecedent
        if (!i_pop_ready[r] && o_pop_valid[r])
          hit_popready_low_tv[r]++;
        // skid rising edge → mechanism active
        if (u_dut.skid_vld_q[r] && !skid_vld_prev[r])
          hit_skid_capture[r]++;
      end
    end
    skid_vld_prev <= u_dut.skid_vld_q;
  end

  // ---- Stimulus ----
  int unsigned seed;
  integer cyc;

  task automatic do_reset();
    rst_n        = 1'b0;
    i_push_valid = '0;
    i_push_data  = '0;
    i_pop_ready  = '0;
    i_drain_req  = 1'b0;
    repeat (3) @(posedge clk);
    rst_n = 1'b1;
    @(posedge clk);
  endtask

  // Directed: fill a row to full, then push with no pop → exercise P1 data-hold + skid.
  // #1 post-edge skew on all stimulus — prevents SVA preponed-region sampling race.
  task automatic directed_fill_then_stall_push(int row);
    @(posedge clk); #1;
    i_pop_ready = '0;
    for (int k = 0; k < row + 4; k++) begin
      i_push_valid       = '0;
      i_push_valid[row]  = 1'b1;
      i_push_data[row]   = 8'(k + 1);
      @(posedge clk); #1;
    end
    repeat (4) begin
      i_push_valid[row] = 1'b1;
      i_push_data[row]  = 8'($random);
      @(posedge clk); #1;
    end
    i_push_valid = '0;
    i_pop_ready  = '1;
    repeat (row + 4) begin @(posedge clk); #1; end
    i_pop_ready = '0;
  endtask

  // Directed: hold pop_ready low while data sits at tail → P2 pop-gate.
  task automatic directed_pop_gate(int row);
    @(posedge clk); #1;
    i_pop_ready = '1;
    for (int k = 0; k < row + 2; k++) begin
      i_push_valid       = '0;
      i_push_valid[row]  = 1'b1;
      i_push_data[row]   = 8'(k + 1);
      @(posedge clk); #1;
    end
    i_push_valid = '0;
    i_pop_ready  = '0;
    repeat (5) begin @(posedge clk); #1; end
    i_pop_ready = '1;
    repeat (row + 2) begin @(posedge clk); #1; end
    i_pop_ready = '0;
  endtask

  // Constrained-random: global stall model (skew FIFO requires lock-step ready).
  // Inputs applied with a post-edge skew (#1) so SVA preponed sampling sees stable
  // values — avoids the zero-skew stimulus/clock race that mis-samples i_pop_ready.
  task automatic random_phase(int n_cyc);
    logic gstall;
    for (int k = 0; k < n_cyc; k++) begin
      @(posedge clk); #1;
      gstall = ($urandom_range(0, 99) < 35);
      for (int r = 0; r < N; r++) begin
        i_push_valid[r] = $urandom_range(0, 1);
        i_push_data[r]  = 8'($urandom);
      end
      i_pop_ready = gstall ? '0 : '1;   // single global stall bit → all lanes
      i_drain_req = ($urandom_range(0, 99) < 10);
    end
    @(posedge clk); #1;
    i_push_valid = '0;
    i_drain_req  = 1'b0;
    i_pop_ready  = '1;
    repeat (N + 2) @(posedge clk);
  endtask

  initial begin
    do_reset();

    // Directed passes per non-trivial row.
    for (int r = 1; r < N; r++) directed_fill_then_stall_push(r);
    do_reset();
    for (int r = 1; r < N; r++) directed_pop_gate(r);
    do_reset();

    // Randomized regression.
    random_phase(4000);

    // ---- Report cover reachability ----
    $display("==== SVA COVER REACHABILITY (per non-trivial row) ====");
    for (int r = 1; r < N; r++) begin
      $display("row %0d : full+push+nopop=%0d  popready_low_tailvalid=%0d  skid_capture=%0d",
               r, hit_full_push_nopop[r], hit_popready_low_tv[r], hit_skid_capture[r]);
    end

    // Non-vacuity gate: every property antecedent must be reached at least once.
    begin
      bit all_reached = 1'b1;
      for (int r = 1; r < N; r++) begin
        if (hit_full_push_nopop[r] == 0) all_reached = 1'b0;
        if (hit_popready_low_tv[r]  == 0) all_reached = 1'b0;
        if (hit_skid_capture[r]     == 0) all_reached = 1'b0;
      end
      if (all_reached)
        $display("SVA_RESULT: PASS (all properties held, all antecedents reached -> non-vacuous)");
      else
        $display("SVA_RESULT: FAIL (vacuous: some property antecedent never reached)");
    end

    $finish;
  end

  // Global watchdog.
  initial begin
    #500000;
    $display("SVA_RESULT: FAIL (timeout)");
    $finish;
  end

endmodule
