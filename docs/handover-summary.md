# Handover Summary — Memory Subsystem Data Tiling Engine

- Date: 2026-05-18
- Phase: P4 RTL Implementation (Wave 5 complete → Wave 6 pending)
- Prepared for: new session continuation

---

## 1. Confirmed Architecture Specification

### System Overview
- **Design**: Memory Subsystem Data Tiling Engine for 16×16 Systolic Array
- **Clock domain**: Single `sys_clk` / `sys_rst_n` — no CDC
- **Dataflow modes**: Weight-Stationary (WS) + Output-Stationary (OS), runtime-selectable via `MODE.dataflow_mode` register
- **Config interface**: APB register file (memory-mapped tile descriptors: base addr, strides, loop bounds, dataflow mode)
- **Double-buffering**: Ping-pong across all three buffer types (act, wgt, out) — compute/fill fully overlap (REQ-F-001)

### 15 RTL Modules (all implemented, all REVIEW_PASS after W5)

| Module | File | Role |
|--------|------|------|
| `agu` | `rtl/agu/agu.sv` | 3-stage address generation (S0/S1/S2), 16-wide fan-out per buffer |
| `apb_regfile` | `rtl/apb_regfile/apb_regfile.sv` | APB config register file |
| `tile_ctrl_fsm` | `rtl/tile_ctrl_fsm/tile_ctrl_fsm.sv` | 8-state master FSM (S_IDLE→S_CONFIGURE→S_FILL_WAIT→S_COMPUTE→S_DRAIN→…) |
| `buffer_toggle` | `rtl/buffer_toggle/buffer_toggle.sv` | Ping-pong bank selector |
| `skew_fifo_act` | `rtl/skew_fifo_act/skew_fifo_act.sv` | Shift-chain skew FIFO, activation (REQ-U-004) |
| `skew_fifo_wgt` | `rtl/skew_fifo_wgt/skew_fifo_wgt.sv` | Shift-chain skew FIFO, weight (REQ-U-004) |
| `sram_act_bank_group` | `rtl/sram_act_bank_group/sram_act_bank_group.sv` | 16 paired SP macro banks, activation |
| `sram_wgt_bank_group` | `rtl/sram_wgt_bank_group/sram_wgt_bank_group.sv` | 16 paired SP macro banks, weight |
| `sram_out_bank_group` | `rtl/sram_out_bank_group/sram_out_bank_group.sv` | 16 paired SP macro banks, output |
| `bank_rd_mux_act` | `rtl/bank_rd_mux_act/bank_rd_mux_act.sv` | Read mux for activation banks |
| `bank_rd_mux_wgt` | `rtl/bank_rd_mux_wgt/bank_rd_mux_wgt.sv` | Read mux for weight banks |
| `sram_sp` | `rtl/common/sram_sp.sv` | Single-port SRAM behavioral wrapper (REQ-U-001, REQ-U-005) |
| `sync_reset` | `rtl/common/sync_reset.sv` | Synchronous reset cell |
| `tiling_engine_top` | `rtl/top/tiling_engine_top.sv` | Top-level integration |

### Key Iron Requirements (P1)

| ID | Requirement | Acceptance |
|----|-------------|-----------|
| REQ-F-001 | Double-buffering; compute/fill overlap | Verified by test |
| REQ-P-001 | Steady-state PE utilization ≥ 95% | cocotb throughput bench |
| REQ-P-002 | Bank conflict rate == 0 (WS + OS) | RTL assertion + event counter |
| REQ-P-003 | Per-tile transition overhead == 0 cycles (steady-state) | Cycle measurement |
| REQ-U-002 | Single `sys_clk` domain | Structural check PASS |
| REQ-U-003 | AGU 3-stage pipeline | Mapped: S0/S1/S2 |
| REQ-U-004 | Shift-chain skew FIFO | `skew_fifo_act` + `skew_fifo_wgt` |

### W5 Bugfixes Applied (CRITICAL — carried forward)

| ID | Module | Bug | Fix |
|----|--------|-----|-----|
| F1 | `apb_regfile` | `wire wr_en` violated "logic only" convention | → `logic wr_en; assign wr_en = ...` |
| F2 | `agu` | `s1_out_gate_q` hardwired 0 → `o_out_addr_valid` always 0; drain semantics broken | Added `i_drain_active` input; gate follows drain phase |
| F3 | `tiling_engine_top` | `fill_complete = i_fill_valid` single-cycle caused FSM oscillation in S_FILL_WAIT | Added `fill_arrived_q` sticky latch |

---

## 2. Lint Status

### Top-Level Filelist (authoritative)
```
verilator --lint-only -Wall --top-module tiling_engine_top -f rtl/filelist_top.f
Result: 0 errors, 0 warnings (Verilator 5.047)   ← after W5 bugfix
```

### Standalone `skew_fifo_wgt` — Known False Positives
Running lint on the module in isolation (without full hierarchy) triggers 5 UNUSEDSIGNAL warnings:
```
%Warning-UNUSEDSIGNAL: rtl/skew_fifo_wgt/skew_fifo_wgt.sv:20: chain_data_q[127:0]
%Warning-UNUSEDSIGNAL: rtl/skew_fifo_wgt/skew_fifo_wgt.sv:21: chain_vld_q[15:0]
%Warning-UNUSEDSIGNAL: rtl/skew_fifo_wgt/skew_fifo_wgt.sv:22: occupancy_q[4:0]
%Warning-UNUSEDSIGNAL: rtl/skew_fifo_wgt/skew_fifo_wgt.sv:23: push_en[0]
%Warning-UNUSEDSIGNAL: rtl/skew_fifo_wgt/skew_fifo_wgt.sv:24: pop_en[0]
%Error: Exiting due to 5 warning(s)
```

**Root cause**: Row 0 is passthrough by design (no shift register); its chain/occupancy/ctrl signals exist in the parameterized array but are unused for `i=0`. Suppressed in-file with `/* verilator lint_off/on UNUSEDSIGNAL */` pragma at lines 19–25. These warnings do **not** appear in top-level lint.

**Action for W6**: Verify pragma coverage is correct when running `make lint` standalone per module. If W6 unit test Makefile invokes single-module lint without the pragma, add `-Wno-UNUSEDSIGNAL` to that module's sim Makefile target, or accept top-level lint as the gate.

---

## 3. W6 Unit Test Plan (Immediate Next Step)

### Context
P4 10-Wave pipeline status:
- W1 Write ✅ W2 Lint ✅ W3 Fix ✅ W4 Review ✅ W5 Bugfix ✅
- **W6 Unit Test → PENDING (start here)**
- W7 CDC, W8 Protocol, W9 Refactor, W10 IntegrationGate — not started

### Test Infrastructure
Test plans already written for all modules:
```
sim/agu/agu_test_plan.md
sim/apb_regfile/apb_regfile_test_plan.md
sim/bank_rd_mux_act/bank_rd_mux_act_test_plan.md
sim/bank_rd_mux_wgt/bank_rd_mux_wgt_test_plan.md
sim/buffer_toggle/buffer_toggle_test_plan.md
sim/skew_fifo_act/skew_fifo_act_test_plan.md
sim/skew_fifo_wgt/skew_fifo_wgt_test_plan.md
sim/sram_act_bank_group/sram_act_bank_group_test_plan.md
sim/sram_out_bank_group/sram_out_bank_group_test_plan.md
sim/sram_wgt_bank_group/sram_wgt_bank_group_test_plan.md
sim/tile_ctrl_fsm/tile_ctrl_fsm_test_plan.md
sim/top/tiling_engine_top_test_plan.md
```
Build command: `make sim TOP=<module>`

### W6 Execution Order (dependency-based)

**Tier 1 — Leaf modules (no sub-module dependencies, run in parallel)**
1. `sram_sp` — SP SRAM wrapper: read/write, chip-select, byte-enable
2. `buffer_toggle` — ping-pong select logic
3. `bank_rd_mux_act` / `bank_rd_mux_wgt` — read mux combinational correctness

**Tier 2 — Bank groups (depend on sram_sp)**
4. `sram_act_bank_group` — 16-bank ping-pong, fill/drain, no bank conflict
5. `sram_wgt_bank_group` — same as above for weights
6. `sram_out_bank_group` — drain-only write path

**Tier 3 — Datapath modules**
7. `skew_fifo_act` — shift-chain depth 0..15, full/empty, drain mode
8. `skew_fifo_wgt` — same; verify lint pragma doesn't block standalone sim
9. `apb_regfile` — write all registers, read-back, tile_start strobe

**Tier 4 — Control path**
10. `agu` — WS mode addr sequence, OS mode addr sequence, 3-cycle pipeline latency, `i_drain_active` gating (F2 regression)
11. `tile_ctrl_fsm` — 8-state FSM traversal: configure→fill_wait→compute→drain→done cycle; `fill_arrived_q` sticky latch (F3 regression)

**Tier 5 — Integration smoke**
12. `tiling_engine_top` — end-to-end tile: configure, fill, compute overlap, drain; PE utilization ≥ 95% (REQ-P-001); bank conflict == 0 (REQ-P-002)

### Priority Regressions for W5 Bugfixes
Must cover in W6, not optional:
- **F2 regression**: `agu` — `o_out_addr_valid` must assert during drain phase when `i_drain_active=1`; must de-assert otherwise
- **F3 regression**: `tiling_engine_top` — `fill_complete` must hold level until FSM acks; no oscillation in S_FILL_WAIT

### Skill to invoke
```
/rtl-agent-team:rtl-p4s-unit-test
```
Or directly spawn `qa-lead` / `rtl-agent-team:p4s-unit-test-orchestrator`.

---

## 4. Open Items Before W7

- [ ] W6 all module unit tests PASS
- [ ] `skew_fifo_wgt` standalone lint pragma verified
- [ ] `lint/reports/` directory created and populated (`make lint` full run)
- [ ] REQ-P-001 ≥ 95% PE utilization measured in `tiling_engine_top` sim
- [ ] REQ-P-002 bank conflict counter == 0 verified
- [ ] Phase 5 verification plan reviewed (formal SVA targets for FSM + AGU)
