# Phase 5 Verification Plan — Memory Subsystem Data Tiling Engine

## Scope

Target modules: `skew_fifo_act`, `skew_fifo_wgt`, `tiling_engine_top`

## Verification Tiers

| Tier | Method | Tool | Scope |
|------|--------|------|-------|
| Stage 1 | SVA Formal (BMC + k-induction + cover) | Verilator --assert | skew_fifo_act, skew_fifo_wgt |
| Tier 3 | cocotb multi-seed regression | cocotb 2.1.0 + icarus | skew_fifo_act, skew_fifo_wgt |
| Integration | Verilator multi-seed sweep | Verilator binary | tiling_engine_top |

## Key Properties Verified

### skew_fifo_act / skew_fifo_wgt

- **P1** Data-hold-when-full: chain full + push + no-pop → data does not change (skid buffer absorbs)
- **P2** Pop-advance gate: `!i_pop_ready` → `!pop_en` (same cycle); occupancy non-decreasing
- **P3** No overflow: `occupancy[row] <= depth(row)` always
- **P4** No underflow: `pop_en → occupancy != 0`
- **P5** Row-0 passthrough: `o_push_ready[0]` always HIGH; `o_pop_valid[0] = i_push_valid[0]`
- **P6** Push-ready gate (wgt only): `o_push_ready[gi] → !skid_vld_q && !i_drain_req`

### tiling_engine_top

- tile_busy asserts within 10000 cycles of start
- tile_done asserts within TIMEOUT cycles, no deadlock
- Global stall (30%) does not corrupt computation or cause hang
- Cycle count monotonically increases with dimension

## Toolchain Notes

- oss-cad-suite yosys lacks Verific → sby with `read -formal` silently drops SVA cells → vacuous PASS
- SVA formal: route to Verilator `--assert` with concurrent SVA bind modules
- Stimulus skew: apply all DUT inputs `#1` after posedge to avoid preponed-region sampling race
- Global stall only for skew FIFO: per-lane independent stall destroys temporal alignment → deadlock
