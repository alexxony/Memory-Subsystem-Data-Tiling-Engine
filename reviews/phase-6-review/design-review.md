# Phase 6 Design Quality Review

- Date: 2026-05-31
- Reviewer: Phase 6 Design Quality Reviewer
- Upper Spec chain: `docs/phase-1-research/iron-requirements.json` → `docs/phase-2-architecture/architecture.md` → `docs/phase-3-uarch/*.md` → `rtl/*/*.sv`
- **verdict: PASS**

Scoring scale and severity labels are the canonical 1–10 / HIGH-MEDIUM-LOW taxonomy shared with `code-review.md`.

## 1. Hierarchical Consistency Matrix (REQ → Spec → Arch → μArch → RTL)

| REQ | Requirement | μArch | RTL Implementation | Status |
|-----|-------------|-------|--------------------|--------|
| REQ-F-001 | Double-buffering | buffer_toggle, sram_* | `buffer_toggle.sv`, `sram_*_bank_group.sv` paired macros | TRACED |
| REQ-F-002 | Zero bank conflicts | agu, sram_* | structural lane↔bank, `agu.sv` per-lane offset | TRACED |
| REQ-F-003 | WS/OS runtime select | agu, apb_regfile | `agu.sv:103-149` mode case; `apb_regfile` MODE reg | TRACED |
| REQ-F-004 | N addr/cycle | agu | `agu.sv:263-270` N-lane parallel address FF | TRACED |
| REQ-F-005 | Diagonal skew | skew_fifo_*, fsm | `skew_fifo_*.sv` per-row chain depth=row_idx | TRACED |
| REQ-F-006 | APB config | apb_regfile | `apb_regfile.sv` 24-reg map | TRACED |
| REQ-F-007 | Tile lifecycle | tile_ctrl_fsm | `tile_ctrl_fsm.sv` 8-state FSM | TRACED |
| REQ-F-008 | valid/ready handshake | skew_fifo_*, sram_out, mux | `skew_fifo_*` push/pop ready; `o_push_ready` backpressure | TRACED |
| REQ-F-009 | Single-port SRAM | sram_* | `sram_sp.sv` 1RW wrapper | TRACED |
| REQ-F-010 | Output ping-pong | sram_out, buffer_toggle | `sram_out_bank_group.sv` buf_idx mux | TRACED |
| REQ-F-011 | Reset to idle | all | async `negedge rst_n` in every module | TRACED |
| REQ-P-001 | ≥95% PE util | agu, skew_fifo_* | zero-bubble AGU + backpressure stall (no data loss) | TRACED |
| REQ-P-003 | 0-cycle tile transition | fsm, buffer_toggle | `S_DONE→S_IDLE` 1-cyc; toggle pulse on S_DONE | TRACED |
| REQ-A-001 | L10 topology (11 blocks) | top | `tiling_engine_top.sv` 11 instances | TRACED |
| REQ-A-002 | N=16 | all | `parameter int N=16` default | TRACED |
| REQ-A-005 | 4-loop AGU | agu | `l_M/l_N/l_K/l_batch` counters | TRACED |
| REQ-A-011 | Skew register-array | skew_fifo_* | shift-register chain (not SRAM) | TRACED |
| REQ-A-012 | 8-state FSM | tile_ctrl_fsm | `state_e` 8 enums | TRACED |
| REQ-U-001..005 | μArch-introduced | sram/apb/agu/skew | SP wrapper, single clk, 3-stage AGU, shift chain, paired macros | TRACED |

**Coverage: 28/28 mapped REQ traced to RTL = 100%. UNMAPPED: 0.**

## 2. Major Design Decisions (rationale + trade-off)

| Decision | Rationale | Trade-off | Assessment |
|----------|-----------|-----------|------------|
| Combinational `bank_rd_mux` (not registered) | SRAM `sram_sp` already adds 1-cycle latency; a 2nd FF created 2 in-flight datums that overflowed the 1-slot skid buffer → deadlock at M≥4 | None negative; reduces latency | SOUND — root-cause-driven, P4-verified |
| 1-slot elastic skid per skew row | Absorbs single SRAM read-latency bubble while preserving FIFO order under backpressure | +1 reg/row area; requires global (not per-lane) stall | SOUND — formally proven (no overflow/underflow) |
| Global stall (`stall` ORs all active lanes) | Skew chains must stay temporally aligned; per-lane stall would skew the skew | Slightly conservative util when only one lane backpressures | SOUND — alignment correctness > marginal util |
| 3-stage AGU pipeline (S0/S1/S2) | 1 GHz / TSMC28 SS-corner timing closure on adder tree + per-lane add | +2 cycle first-tile latency (bounded, REQ-P-005) | SOUND — timing-driven |
| Paired SP macros for ping-pong | Single-port SRAM (REQ-F-009) + simultaneous compute-read / fill-write → two physical halves | 2× macro count vs true dual-port | SOUND — meets SP constraint, disjoint-access invariant holds |
| Shadow-commit APB register file | Atomic config update on `i_configure_pulse`; SW can stage registers mid-tile without corrupting active tile | 2× config register area | SOUND — standard accelerator pattern |
| Same-cycle combinational stall masking of `o_*_valid` | Eliminates 1-cycle slip on backpressure (P5 open item) | Combinational path from FIFO ready → valid (timing watch) | SOUND — confirmed closed |

## 3. Interface Quality (coupling / cohesion)

| Boundary | Coupling | Cohesion | Note |
|----------|----------|----------|------|
| apb_regfile → fsm/agu | Low (clean config bus) | High | Decoded config fan-out only |
| fsm → agu | Low (`tile_start`, `mode`, `drain_req`) | High | Lifecycle pulses |
| agu → sram_* | Low (addr + ce) | High | Address/enable only |
| sram_* → bank_rd_mux → skew_fifo | Low (data + valid) | High | 1-cycle pipeline, latency-compensated |
| skew_fifo → SA edges | Low (valid/ready) | High | Standard handshake |
| backpressure (skew → agu) | Medium (`o_push_ready`, `skew_full` feedback) | High | Closed-loop, required by design |

No excessive coupling. The only closed feedback loop (skew→AGU backpressure) is intentional and verified.

## 4. Scalability / Extensibility

- `N`, `DATA_W`, `ACC_W`, `ADDR_W`, `STRIDE_W`, `BOUND_W` fully parameterized; sweep N=2/4/8/16 all PASS.
- WS/OS modes use a 2-bit field with 2 reserved encodings — room for additional dataflows (counters hold on reserved modes, safe default).
- Adding a 5th loop axis would require AGU cascade rework (CR-2 nesting) — moderate effort.

## 5. Design Debt Inventory

| Item | Location | Severity | Note |
|------|----------|----------|------|
| AGU 5-level carry nesting | `agu.sv:103-149` | MEDIUM | Maintainability (see code-review CR-2) |
| Drain-count magic `2*N+15` | `tile_ctrl_fsm.sv:87` | LOW | Tie to pipeline-depth localparam (CR-4) |
| Empty `if(i_psel)` block | `apb_regfile.sv:150` | MEDIUM | Dead code (CR-1) |
| bank_rd_mux duplication | DR-3 below | LOW | Intentional (act/wgt contract independence) |
| `sram_sp` RDW = 0 undocumented contract | `sram_sp.sv:27` | LOW | Document no-read-on-write (CR-6) |

## 6. Phase 5 Bug Classification (design-level vs implementation-level)

| Bug (origin) | Class | Rationale |
|--------------|-------|-----------|
| bank_rd_mux 2-cycle latency → skid overflow | **Design-level** | Pipeline-depth/skid-sizing interaction; fixed by removing a register stage (architectural) |
| AGU `o_push_ready` gating slip risk | **Design-level (closed)** | Backpressure timing contract; resolved by same-cycle combinational masking |
| skid/drain gating on `i_drain_req` (stranded data) | **Implementation-level** | Local gating condition fix in skew FIFO |
| APB sync race / AGU valid-stall deadlock (commit d4abffa) | **Implementation-level** | Handshake/enable-condition fixes |

No open design-level bugs remain.

## Findings

### MEDIUM DR-1: Backpressure feedback creates a combinational timing path
`agu.sv:70-71` `stall` ← `~i_fifo_*_push_ready` ← `skew_fifo` `~skid_vld_q`. This is registered on the skew side (`skid_vld_q`), so the path is reg→comb(AGU stall)→comb(valid mask)→reg, single cycle. Functionally correct; flag for STA to confirm it closes at 1 GHz (P4 budget claims it does — confirm in P5B/synth). Design-level watch item.

### LOW DR-2: Drain budget over-provisioned
`tile_ctrl_fsm.sv:87` `drain_counter = 2*N+15` then waits additionally for `i_skew_empty==2'b11`. The counter floor plus empty-AND gate is belt-and-suspenders — safe but the counter alone may dominate for small tiles, adding fixed drain latency. Acceptable; tune later if tile-transition latency matters.

### LOW DR-3: act/wgt module duplication is intentional
`bank_rd_mux_act` and `_wgt` (and the skew FIFO act/wgt pair) are near-identical. Kept separate to preserve independent I/O contracts and allow future asymmetric evolution (e.g., wgt-only gating). Documented design choice, not debt. Cross-ref code-review CR-5.

## Verdict

**PASS.** The design exhibits full 100% requirement traceability (28/28), sound and well-justified architectural decisions, low inter-module coupling with a single intentional verified feedback loop, and clean parameterized scalability (N=2/4/8/16 verified). No open design-level bugs. All findings are MEDIUM/LOW with the lone watch item (DR-1) being a synthesis-timing confirmation deferred to P5B/synth, not a correctness risk.

## Consistency Check 1 Log
- Date: 2026-05-31
- Items checked: 5 (scoring scale, severity labels, terminology, finding overlap, module names)
- Inconsistencies found: 1
- Corrections applied:
  - DR-1 (combinational backpressure timing) reconciled with code-review.md's same-cycle stall closure analysis. Agreed framing: functionally closed P5 open item; STA timing confirmation deferred to P5B/synth.
  - Verified shared 1–10 scoring scale and HIGH/MEDIUM/LOW severity taxonomy with code-review.md.
  - Confirmed bidirectional finding links (DR-3 ↔ CR-5; §5 debt inventory cites CR-1/CR-2/CR-4/CR-6).
  - Module naming standardized to rtl/ directory names.

## Consistency Check 2 Log
- Date: 2026-05-31
- Items checked: 6 (narrative coherence, traceability, completeness, terminology, no contradictions, diagram consistency)
- Inconsistencies found: 0
- Corrections applied: none — the 28/28 REQ trace matches design-note appendix A.8; DR-1 timing watch is consistently framed as functionally-closed/STA-pending across improvements (F7/QW-3) and appendix A.7; severity taxonomy and module names align across all 4 deliverables.
