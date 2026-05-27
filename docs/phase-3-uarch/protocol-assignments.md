# Protocol Assignments — Phase 3

- Phase: 3 (Microarchitecture)
- Date: 2026-05-11

## 1. Protocol Inventory

Supported protocol classes for internal interfaces:
- **APB** (mandated by REQ-A-009): host configuration
- **valid/ready** (REQ-F-008): SA-facing edges, skew FIFO push/pop
- **always-valid** (no handshake): steady-state datapath where downstream cannot stall (AGU↔SRAM)
- **level/pulse fan-out**: control signals (FSM strobes, mode select)

No AXI-Stream, no credit-based protocols. Internal-only design.

## 2. Interface Protocol Table

Source `architecture.md §8` plus Phase 3 sub-block clarifications.

### 2.1 External boundary protocols

| Interface | Protocol | Justification |
|-----------|----------|---------------|
| host ↔ apb_regfile | APB (32b/12b) | REQ-A-009 spec-mandated |
| tile_ctrl_fsm ↔ host (i_tile_start, o_tile_done, etc.) | level/pulse | Single-event lifecycle signals |
| skew_fifo_act ↔ external SA west edge | valid/ready (per-row × 16) | REQ-F-008 — SA may backpressure per-row |
| skew_fifo_wgt ↔ external SA north edge | valid/ready (per-col × 16) | REQ-F-008 |
| external SA south edge ↔ sram_out_bank_group | valid/ready (per-col × 16) | REQ-F-008; o_out_ready=1 always in steady state |
| sram_fill_interface ↔ external fill agent | custom valid/ready bundle (ADR-001) | Replaces AXI per OPEN-1-006 |

### 2.2 Internal interfaces

| Producer → Consumer | Protocol | Justification |
|---------------------|----------|---------------|
| apb_regfile → tile_ctrl_fsm (CTRL.enable, CTRL.tile_start pulse) | level + 1-cyc pulse | W1P semantics; FSM samples on edge |
| apb_regfile → agu (tile_descriptor bundle) | static-level (frozen during tile) | Configuration is unchanged during running tile; no handshake |
| apb_regfile → buffer_toggle (init) | level | Reset-relative |
| tile_ctrl_fsm → agu (o_agu_tile_start, o_agu_mode, drain_req) | pulse + level | FSM transition edge |
| tile_ctrl_fsm → buffer_toggle (toggle_pulse) | 1-cyc pulse | Single edge per tile boundary |
| tile_ctrl_fsm → skew_fifo_*.drain_req | level | Asserted throughout S_DRAIN |
| buffer_toggle → sram_*_bank_group | level | port mux select |
| agu → sram_act/wgt/out (16 addr) | always-valid, no handshake | SRAM accepts 1 RW per cyc unconditionally (REQ-F-009) |
| sram_*_bank_group → bank_rd_mux_* | 1-cyc level (registered) | Fixed-latency SRAM read |
| bank_rd_mux_* → skew_fifo_*.push | level + valid | Always push when valid asserted |
| skew_fifo_* → o_*_data (16 × 8b) to SA | valid/ready handshake (per-lane) | REQ-F-008 explicit |
| skew_fifo_full → agu.stall | level | Backpressure propagation |
| external SA out_data → sram_out write | valid/ready, o_ready=1 in steady-state | REQ-F-008 (output edge) |
| sram_fill → sram_*_bank_group fill port | per-target/per-bank addressed valid/ready | Top-level fill protocol expanded into per-bank port |

## 3. Protocol Verification Plan

Phase 5 SVA suite will verify:
- APB protocol compliance (`o_pready` semantics, no glitches on `o_prdata`)
- valid/ready stable during !ready (REQ-F-008 derived property)
- skew FIFO underflow/overflow == 0 (REQ-F-005 ac4/ac5)
- AGU stall propagation latency ≤ 1 cycle (REQ-F-008 ac2)

## 4. Protocol-Domain-Consult Notes

For this design, protocol choices are all derived from upstream iron:
- REQ-F-008 mandates valid/ready at SA edges
- REQ-A-009 mandates APB at config
- REQ-F-009 mandates 1RW SRAM (eliminates need for SRAM arbitration protocol)

No external domain consult was required — all protocol choices are
unambiguous given the upstream iron set.

## 5. REQ Traceability

- REQ-F-006, REQ-A-009 → APB
- REQ-F-008 → valid/ready at SA edges
- REQ-F-009 → SRAM 1RW (no arbiter protocol)
