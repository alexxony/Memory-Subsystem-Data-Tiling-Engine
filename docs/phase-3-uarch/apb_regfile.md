# μArch Spec — `apb_regfile`

- Phase: 3 (Microarchitecture)
- Date: 2026-05-11
- Upstream: architecture.md §3.1
- Iron: REQ-F-006, REQ-F-007, REQ-F-011, REQ-A-009

## 1. Purpose

APB slave with 24 memory-mapped registers (96 B). Provides tile descriptor,
mode, and status to the rest of the design. Shadow registers absorb writes
during tile_busy; effective values commit on next `tile_start` strobe.

## 2. Sub-block Decomposition

```d2
direction: down

apb_regfile: "apb_regfile (top)" {
  apb_fsm: "apb_slave_fsm (IDLE -> SETUP -> ACCESS)" {shape: rectangle}
  addr_dec: "apb_addr_decoder (12b addr -> 5b reg sel)" {shape: rectangle}
  rd_mux: "apb_rd_mux (24-to-1 32b mux + zero-extend reserved)" {shape: rectangle}
  reg_array: "config_reg_array (24x 32b FF)" {shape: rectangle}
  shadow_array: "shadow_reg_array (write during busy)" {shape: rectangle}
  commit_ctrl: "commit_controller (tile_start edge -> shadow->main)" {shape: rectangle}
  status_mux: "status_reg_mux (STATUS/IRQ_STATUS from FSM/IRQ)" {shape: rectangle}
}
```

## 3. Clock Domain Assignment & OPEN-2-002 Resolution

**OPEN-2-002 resolution**: `i_pclk == sys_clk` (single-domain, **default**).

Rationale:
- Phase 1 io_definition.json io_review_notes lists APB clock "may equal sys_clk".
- The Tiling Engine is integrated as a sub-component of a larger SoC; the host
  bus and compute domain are conventionally on the same fabric clock in TSMC
  28nm SoC platforms.
- Phase 2 hw-candidate-review.md does not require independent host bus.
- CDC verification effort (+10 cycles latency, separate sync/handshake for
  tile_start, busy, irq) does not produce architectural value at this scope.
- If a future SoC integrator requires `i_pclk ≠ sys_clk`, a wrapper-level
  synchronizer module (2FF for status, handshake for tile_start commit) is
  added without touching this block — Phase 3 documents this insertion point.

Decision logged as REQ-U-002 (resolves OPEN-2-002).

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| All `apb_regfile.*` | `sys_clk` (== `i_pclk`) | `sys_rst_n` (== `i_presetn`) |

## 4. Protocol Assignment per Interface

| Interface | Protocol | Justification |
|-----------|----------|---------------|
| `i_pclk/...` → apb_fsm | APB (REQ-A-009) | Spec-mandated |
| reg_array → agu (tile_descriptor bundle) | static-level bundle | Once latched, no handshake required during tile |
| reg_array → tile_ctrl_fsm (CTRL.enable/tile_start) | level + 1-cycle pulse | tile_start is W1P (write-one-pulse) → 1-cycle pulse to FSM |
| tile_ctrl_fsm → STATUS reg (busy/done/error/buffer_idx) | level fan-in to RO reg | Status reads always-readable |

## 5. Register Map (per architecture.md §3.1)

24 registers × 4 B = 96 B. Address space allocated: 4 KiB. Unused offsets read 0.

| Offset | Reg | RW | Reset | Effective |
|--------|-----|----|----|------------|
| 0x000 | CTRL | RW | 0 | enable: continuous; tile_start: pulse; soft_rst: pulse; irq_en: continuous |
| 0x004 | STATUS | RO | 0 | live status from tile_ctrl_fsm |
| 0x008 | MODE | RW | 0 | dataflow_mode commits at S_CONFIGURE |
| 0x010-0x01C | TILE_M/N/K/BATCH | RW | 0 | commits at S_CONFIGURE |
| 0x020-0x04C | ACT_/WGT_/OUT_ BASE+STRIDES | RW | 0 | commits at S_CONFIGURE |
| 0x058 | IRQ_CLR | W1C | n/a | clears IRQ_STATUS bits |
| 0x05C | IRQ_STATUS | RO | 0 | tile_done, error |

## 6. FSM Inventory

```mermaid
stateDiagram-v2
  [*] --> A_IDLE
  A_IDLE --> A_SETUP: i_psel & !i_penable
  A_SETUP --> A_ACCESS: i_psel & i_penable
  A_ACCESS --> A_IDLE: o_pready (1 cycle access)
```

3 states, 2-bit encoding. Reset → A_IDLE within 1 cycle.

`o_pready` asserted continuously in A_ACCESS (zero wait states).

## 7. Register Storage Decision

- 24 registers × 32 bits = 768 bits, single domain, 1 R / 1 W per cycle (APB sequential access)
- Per policy table (≤4096 bits, ≤2 ports): SRAM wrapper would be valid, but
  - Combinational read needed (APB ACCESS phase issues read; o_prdata in same cycle as o_pready) → SRAM 1-cycle read latency violates protocol
  - Reset to documented defaults required (mostly 0, but soft-reset semantics need known state)
- **Decision**: flip-flop array (per policy "Exceptions requiring register file regardless of size: Combinational read required by downstream logic" + "Reset to non-zero value").

## 8. Configuration Freeze Mechanism (REQ-F-006 ac2)

- All non-CTRL writable registers exist as `shadow_reg` + `main_reg` pair.
- Writes hit `shadow_reg` always.
- On `tile_start` pulse (W1P bit in CTRL): `commit_ctrl` copies all shadow→main
  in one cycle. `main_reg` values drive AGU/FSM during tile.
- Reads return `shadow_reg` (so software sees what it wrote) — except STATUS/
  IRQ_STATUS which are RO live signals.

REQ-F-006 ac2 verified: mid-tile writes do not corrupt running tile.

## 9. Storage Inventory

| Storage | Bits | Type | Rationale |
|---------|------|------|-----------|
| main_reg_array (24×32) | 768 | FF | combinational read + reset defaults |
| shadow_reg_array (subset, ~21 RW regs ×32) | 672 | FF | shadow-commit semantics |
| apb_fsm state | 2 | FF | 3-state encoding |
| **Total** | **≈1.4 kb** | FF | Below 4096-bit threshold; multi-port style read |

## 10. Signal Naming (lowRISC convention)

`clk` ← internally driven from `i_pclk` (tied to sys_clk per OPEN-2-002).
`rst_n` ← internally driven from `i_presetn`.

APB-protocol signals retain APB names per spec: `i_psel, i_penable, i_pwrite, i_paddr, i_pwdata, o_prdata, o_pready`.

## 11. REQ Traceability (this module)

| REQ | Section |
|-----|---------|
| REQ-F-006 | §5, §8 |
| REQ-F-007 (tile_start, irq) | §5 CTRL, §5 IRQ_STATUS |
| REQ-F-011 | §5 reset column |
| REQ-A-009 | §6 APB FSM |
| REQ-U-002 (OPEN-2-002 single-domain) | §3 |
