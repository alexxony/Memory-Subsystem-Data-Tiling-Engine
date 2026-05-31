# Phase 5 Regression Results

Date: 2026-05-31

## Tier 3: cocotb Multi-Seed Regression

Tool: cocotb 2.1.0-dev + icarus verilog 14.0
DUT param: N=4, DATA_W=8

### skew_fifo_act (test_skew_fifo_act.py)

| Test | Description | Result | Sim Time |
|------|-------------|--------|----------|
| T1 | reset_clears_state | PASS | 40 ns |
| T2 | passthrough_row0 | PASS | 51 ns |
| T3 | single_row_fill_drain (rows 1-3) | PASS | 421 ns |
| T4 | skid_absorption (rows 1-3) | PASS | 480 ns |
| T5 | global_stall_stress (2000 cyc, 30%) | PASS | 20120 ns |
| T6 | drain_req_handshake (rows 1-3) | PASS | 391 ns |
| T7 | multi_seed_regression (5 seeds × 1000 cyc) | PASS | 50600 ns |

Seeds (T7): 0x1234, 0xABCD, 0xDEAD, 0xBEEF, 0xF00D — all PASS

### skew_fifo_wgt (test_skew_fifo_wgt.py)

| Test | Description | Result | Sim Time |
|------|-------------|--------|----------|
| T1 | reset_clears_state | PASS | 40 ns |
| T2 | passthrough_row0 | PASS | 51 ns |
| T3 | single_row_fill_drain | PASS | 421 ns |
| T4 | skid_absorption | PASS | 480 ns |
| T5 | global_stall_stress (2000 cyc, 30%) | PASS | 20120 ns |
| T6 | drain_req_handshake (drain_req path) | PASS | 391 ns |
| T7 | multi_seed_regression (5 seeds × 1000 cyc, drain_req injected) | PASS | 50600 ns |

Seeds (T7): 0x1234, 0xABCD, 0xDEAD, 0xBEEF, 0xF00D — all PASS

---

## Integration: tiling_engine_top Multi-Seed Sweep

Tool: Verilator 5.047 binary + +verilator+seed+N
TB: `sim/top/tb_tiling_engine_top.sv` (global stall 30%, TIMEOUT=200000)

### Seed Sweep (M=2, N=2, K=2)

| Seed | tile_busy | tile_done cycle | Result |
|------|-----------|----------------|--------|
| 1234 | ✓ cycle 0 | 65 | PASS |
| 5678 | ✓ cycle 0 | 64 | PASS |
| 9999 | ✓ cycle 0 | 61 | PASS |
| 42 | ✓ cycle 0 | 62 | PASS |
| 57005 | ✓ cycle 0 | 62 | PASS |

### Dimension Sweep (seed=1234, stall=30%)

| M×N×K | tile_done cycle | Result |
|-------|----------------|--------|
| 2×2×2 | 65 | PASS |
| 4×4×4 | 200 | PASS |
| 8×8×8 | 1299 | PASS |

Cycle count monotonically increases with dimension — correct skew FIFO latency scaling confirmed.

**ALL SEEDS PASSED. No deadlock. No data overwrite.**
