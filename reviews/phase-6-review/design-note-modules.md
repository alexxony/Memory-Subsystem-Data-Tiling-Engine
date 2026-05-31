# Design Note — Per-Module Detail

Companion to `design-note-overview.md`. Each module documents Purpose, WHY (rationale/alternatives), HOW (connections), I/O, internal structure, FSM/timing where applicable, edge cases, and WHAT-IF.

---

## M0. tiling_engine_top

**Purpose:** Structural top integrating 11 sub-blocks on a single `clk`/`rst_n` domain. No datapath logic of its own beyond fill-decode and read-latency compensation.

**WHY:** A flat structural top keeps hierarchy shallow (L10 topology, REQ-A-001) and makes the dataflow auditable. The only top-level combinational logic is the SRAM fill-address decode (fan single-bank fill to N-wide buses) and the `o_fill_rdata` read mux — kept here because they are glue, not module-internal behavior.

**HOW (key connections):**
- `agu_act_valid`/`agu_wgt_valid` are registered one cycle (`act_ce_d1`/`wgt_ce_d1`, `tiling_engine_top.sv:195-203`) to align the SRAM 1-cycle read latency with the mux valid.
- `skew_*_push_ready` feeds back into AGU (`:295-296`) closing the backpressure loop.
- `fill_complete` is a sticky level (`fill_arrived_q`, `:129-137`) so the FSM `S_FILL_WAIT` sees a stable completion signal; cleared on `o_tile_done` to re-arm.

**WHAT-IF:** If SRAM read latency became 2 cycles, `act_ce_d1`/`wgt_ce_d1` would need a 2-deep shift and the skew skid depth would need re-sizing (this exact interaction caused the bank_rd_mux bug — see M8).

---

## M1. apb_regfile

**Purpose:** APB3 slave; 24×32-bit config registers with shadow-commit semantics. Drives AGU bounds/bases/strides and FSM enable/start/mode.

**WHY shadow-commit:** Software may stage a new tile's configuration mid-execution. Writing directly to live AGU inputs would corrupt the in-flight tile. Shadow registers hold pending values; an atomic commit on `i_configure_pulse` (FSM `S_CONFIGURE` entry) copies shadow→main. **Alternative rejected:** double-write barrier in SW — fragile, pushes timing burden to firmware.

**I/O Table (verified against RTL ports):**

| Port | Width | Dir | Description |
|------|------|-----|-------------|
| `i_psel/i_penable/i_pwrite` | 1 | in | APB control |
| `i_paddr` | 12 | in | Register offset |
| `i_pwdata` / `o_prdata` | 32 | in/out | APB data |
| `o_pready` | 1 | out | APB ready (A_ACCESS) |
| `i_configure_pulse` | 1 | in | shadow→main commit trigger |
| `o_ctrl_tile_start` | 1 | out | W1P tile start pulse |
| `o_mode_dataflow` | 2 | out | WS/OS select |
| `o_tile_M/N/K/batch` | 12 | out | Loop bounds |
| `o_*_base`, `o_*_stride_*` | 32 | out | 12 address parameters |

**FSM (APB):**
```mermaid
stateDiagram-v2
  [*] --> A_IDLE
  A_IDLE --> A_SETUP: psel & !penable
  A_IDLE --> A_ACCESS: psel & penable
  A_SETUP --> A_ACCESS: psel & penable
  A_ACCESS --> A_IDLE
```

**Edge cases / gotchas:**
- `tile_start_pulse` is write-1-pulse (W1P): default-deasserted each cycle (`:152`), set only on CTRL write bit[1].
- IRQ status bits are sticky (`irq_done_q`/`irq_error_q`), cleared via `L_REG_IRQ_CLR` W1C.
- Upper bits of MODE/TILE registers stored for SW visibility but unused by hardware (`lint_off UNUSEDSIGNAL`, documented).
- Dead code: empty `if (i_psel) begin end` at `:150` (code-review CR-1 — remove).

**WHAT-IF:** Adding a register only needs a new `L_REG_*` localparam + write/read case arms + output assign. Map has holes reserved.

---

## M2. tile_ctrl_fsm

**Purpose:** 8-state tile lifecycle controller (REQ-A-012). Sequences configure→fill→compute→drain→done with abort handling.

**WHY 8 states with explicit DRAIN:** The skew chains hold in-flight data after the AGU emits its last address. `S_DRAIN` asserts `o_skew_drain_req` to flush them and waits until both skew FIFOs report empty AND a worst-case counter expires before declaring done. **Alternative rejected:** fixed-cycle drain — would either over-wait (latency) or under-wait (data loss) across tile dimensions.

**FSM:**
```mermaid
stateDiagram-v2
  [*] --> S_IDLE
  S_IDLE --> S_CONFIGURE: enable & tile_start
  S_IDLE --> S_ABORT: tile_abort
  S_CONFIGURE --> S_FILL_WAIT: 1-cyc commit
  S_FILL_WAIT --> S_COMPUTE: fill_complete
  S_COMPUTE --> S_DRAIN: agu_last_addr
  S_DRAIN --> S_DONE: drain_cnt==0 & skew_empty==11
  S_DONE --> S_IDLE
  S_ABORT --> S_IDLE: abort_timer==4
  S_CONFIGURE --> S_ABORT: tile_abort
  S_FILL_WAIT --> S_ABORT: tile_abort
  S_COMPUTE --> S_ABORT: tile_abort
  S_DRAIN --> S_ABORT: tile_abort
```

**I/O highlights:** `o_agu_tile_start` pulses in `S_CONFIGURE`; `o_skew_drain_req` level-high in `S_DRAIN`; `o_buffer_toggle_pulse` pulses in `S_DONE`.

**Edge cases:**
- Drain budget `drain_counter = 2*N+15` (`:87`) — worst-case skew chain depth (≤N) ×2 + pipeline flush margin (15). Belt-and-suspenders with the `skew_empty` gate (design-review DR-2). Magic `15` flagged as CR-4.
- Abort from any active state → `S_ABORT` → 4-cycle settle → `S_IDLE`.

**WHAT-IF:** A deeper SA or extra pipeline stage requires bumping the `15` margin (hence the recommendation to localparam it against pipeline depth).

---

## M3. agu (Address Generation Unit)

**Purpose:** Generate N=16 parallel addresses/cycle for ACT/WGT/OUT across a 4-loop (M/N/K/batch) iteration space, in WS or OS order (REQ-F-003/004, REQ-A-005).

**WHY 3-stage pipeline (S0/S1/S2):** At 1 GHz on TSMC28 SS-corner, the path `counter → stride multiply → 5-input adder tree → per-lane add` does not close in one cycle. Splitting into S0 (products), S1 (registered scalar base via adder tree), S2 (registered per-lane offset add) meets timing at the cost of +2 cycle first-tile latency (bounded, REQ-P-005). **Alternative rejected:** single-cycle combinational AGU — fails STA.

**HOW (pipeline):**
```mermaid
flowchart LR
  C[loop counters l_M/l_N/l_K/l_batch] --> S0[S0: l_i × stride_i products]
  S0 --> S1[S1 reg: base + Σ products<br/>+ wgt/out gate latch]
  S1 --> S2[S2 reg: scalar_base + k×lane_stride<br/>per-lane × N]
  S2 --> O[o_*_addr / o_*_addr_valid]
  FB[skew o_push_ready / skew_full] -->|stall| C
  FB -->|stall mask| O
```

**Backpressure (HOW, critical):** `stall` (`:69-71`) = combinational OR of `(skew_full | ~push_ready) & lane_mask` over active lanes. When asserted it:
1. freezes loop counters (`:102` `if (agu_active_q && !stall)`),
2. freezes S1 and S2 registers (`:229`, `:262` `else if (!stall)`),
3. masks all output valids `o_*_addr_valid = valid_q & {N{!stall}}` (`:277-279`).

All three happen in the **same cycle** backpressure arrives — no 1-cycle slip. This closes the P5 open item.

**Lane masking:** `act_lane_mask[i] = i < tile_bound_M`, `wgt_lane_mask[i] = i < tile_bound_N` (`:63-68`). Only active lanes participate in stall and emit valid → zero bank conflicts (REQ-F-002), correct sub-16 tiles.

**Edge cases:**
- WS weight gate (`:235`): weights emitted only when `l_M==0 && l_N==0` (weight reuse). OS emits every cycle.
- Reserved modes (`2'b10/11`): counters hold (`default: ;`) — safe no-op.
- `last_now` (`:113`/`:136`): innermost overflow with all outer axes terminal → `o_last_addr_pulse`, AGU deactivates.

**WHAT-IF:** Adding a 5th loop axis requires extending the carry cascade (`:103-149`, currently 5-deep nesting, code-review CR-2) and adding a product/stride pair. Moderate effort; the adder tree in S1 would widen.

---

## M4. skew_fifo_act

**Purpose:** Delay activation row `i` by `i` cycles so data enters the SA on the diagonal wavefront (REQ-F-005). Row 0 = passthrough; row `i` = shift chain of depth `i`.

**WHY shift-register chain + elastic skid (REQ-U-004, REQ-A-011):** The skew is a *rigid* per-row delay — a register-array shift chain realizes depth = row index exactly. But SRAM read latency is 1 cycle: when the downstream SA stalls, one in-flight datum is already committed and arrives next cycle. Without elastic storage, that datum overwrites the chain → data loss → count desync → **deadlock**. A 1-slot skid buffer per row absorbs exactly that single bubble. `o_push_ready` tells the AGU to stop issuing addresses while the skid is occupied. **Alternative rejected:** elastic FIFO per lane — destroys the deterministic per-lane skew; per-lane stall breaks inter-lane alignment.

**HOW (per-row internal structure):**
```d2
direction: right
push: i_push_valid / i_push_data
skid: skid slot (1 reg)
chain: shift chain (depth = row idx)
pop: o_pop_valid / o_pop_data
push -> skid: capture if chain !accept
skid -> chain: drain when accept
push -> chain: direct if accept & !skid
chain -> pop: tail stage
ready: o_push_ready = ~skid_vld & ~drain_req
```

**Key invariants (formally PROVEN, appendix §A.4):**
- No overflow: `occupancy[row] ≤ depth(row)`.
- No underflow: `pop_en → occupancy ≠ 0`.
- Pop gate immediate: `!pop_ready → !pop_en` (same cycle).
- Data hold: full + push + no-pop → chain data stable.
- Row 0 `push_ready` always high (passthrough).

**Edge cases / gotchas:**
- `i_drain_req` is **NOT** gated on `s0_vld_c` / skid capture (`:84-86,110`): the AGU pipeline still has 1 in-flight datum when drain first asserts; gating it would strand data and prevent `o_skew_empty`.
- `drain_flush_c` (`:99-106`): in drain, if the tail is empty but inner stages hold data, force a shift so the SA can pop it (occupancy unchanged — no net push/pop).
- `chain_accept_c` uses tail-valid (not `chain_full`): `occ<depth` does not guarantee the tail is free; using tail-valid prevents shift-overwrite (`:78-81`).

**WHAT-IF:** A 2-cycle upstream latency would require a 2-slot skid; the `o_push_ready` deassert threshold and AGU stall depth would change accordingly.

---

## M5. skew_fifo_wgt

**Purpose:** Mirror of M4 for weight columns (per-column delay). Same microarchitecture, plus a `i_drain_req`-aware push-ready gate (`o_push_ready = ~skid_vld & ~drain_req`) and an extra proven property P6 (`push_ready → !skid_vld && !drain_req`).

**WHY a separate module (not shared):** Keeps the ACT/WGT I/O contracts independent so they can evolve asymmetrically (e.g., the wgt path already carries drain-req semantics into push-ready). Documented intentional duplication (code-review CR-5, design-review DR-3). **Trade-off:** ~maintenance of two near-identical files vs. parameterization rigidity.

**WHAT-IF:** Same as M4. If act/wgt skew behavior were ever proven permanently identical, a single parameterized `skew_fifo` would remove the duplication.

---

## M6. sram_act_bank_group / sram_wgt_bank_group

**Purpose:** 16 row/column banks, each a paired single-port macro (bufA/bufB) for ping-pong double-buffering (REQ-F-001/009, REQ-U-001/005).

**WHY paired SP macros:** REQ-F-009 mandates single-port SRAM, but compute (read) and fill (write) must proceed concurrently. Two physical halves per bank, selected by `compute_buf_idx`/`fill_buf_idx` (disjoint by the ping-pong invariant `compute_idx == ~fill_idx`), give concurrent access without a true dual-port macro. **Alternative rejected:** dual-port SRAM — violates REQ-F-009 and costs more area.

**HOW:** `always_comb` (`:48-76`) routes compute→bufA / fill→bufB when `compute_buf_idx==0`, swapped otherwise. Read mux selects the active compute half (`:79-83`). 32 SP macros instantiated via generate (`u_mem_bufA`/`u_mem_bufB`).

**Edge cases:** SRAM has no functional reset (gated by `i_ce`); `rst_n` tied to `unused_rst_n`. Disjoint-access invariant is what makes the no-read-on-write SP policy safe.

**WHAT-IF:** Triple-buffering would need a 2-bit index and 3 macros/bank; the comb router generalizes to a case on the index.

---

## M7. sram_out_bank_group

**Purpose:** 16 column banks × paired SP macros, 32-bit accumulator width, for SA south-edge write-back with ping-pong read-out (REQ-F-001/009/010).

**HOW:** SA writes (`i_sa_valid` → ce+we) go to the compute half; fill/drain reads come from the other half (`:40-67`). `o_sa_ready` is always high (`:65`) — steady-state SA back-pressure not required (REQ-F-008). `o_fill_rdata` returns the non-compute half.

**WHAT-IF:** If the SA could outpace SRAM write bandwidth, `o_sa_ready` would need real backpressure logic; currently a documented always-ready assumption.

---

## M8. bank_rd_mux_act / bank_rd_mux_wgt

**Purpose:** Thin per-lane passthrough from SRAM read data to skew-FIFO push (`o_data = i_rdata`, `o_valid = i_rvalid`).

**WHY combinational (the critical bug fix):** The SRAM wrapper already registers reads (1 cycle). An earlier registered version of this mux added a **second** register → 2 cycles total latency → 2 in-flight datums when the chain stalled → the second overflowed the 1-slot skid → silent data loss and deadlock for M≥4. Making the mux combinational restores single-cycle latency, matching the skid depth. **This is the single most important design lesson in the project.** Header comment in both files documents the root cause.

**HOW:** `clk`/`rst_n` are present but unused (`lint_off UNUSEDSIGNAL`) — kept for interface uniformity and future registered variants.

**WHAT-IF:** Any future need to register here MUST be accompanied by a matching increase in skew skid depth and AGU stall pipeline depth.

---

## M9. buffer_toggle

**Purpose:** Generate `compute_buf_idx` / `fill_buf_idx` for ping-pong (REQ-F-001/010/011).

**WHY reset (compute=0, fill=1):** Starts the two pointers on disjoint halves so the first tile computes one half while fill targets the other. `compute` toggles on `S_DONE` pulse; `fill` toggles on fill-done. The disjoint invariant is what the SRAM bank groups rely on.

**WHAT-IF:** For >2 buffers, replace the single-bit toggles with modulo-K counters.

---

## M10. sram_sp (common wrapper)

**Purpose:** Single-port (1RW) SRAM behavioral model; `ifdef SYNTHESIS` swap point for a vendor macro. 1-cycle registered read.

**HOW:** `always_ff` (`:24-32`): on `i_ce`, write updates `mem` and zeroes `o_rdata`; read returns `mem[i_addr]` next cycle. Read-during-write is not supported (returns 0 on write) — safe here because compute/fill never hit the same half (code-review CR-6: document the contract).

**WHAT-IF:** A foundry macro with different read latency or RDW behavior would ripple into the read-latency compensation (top M0) and skid sizing (M4).
