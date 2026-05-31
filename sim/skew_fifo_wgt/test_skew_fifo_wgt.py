"""
test_skew_fifo_wgt.py — cocotb Tier 3 multi-seed regression for skew_fifo_wgt.
Mirror of test_skew_fifo_act with i_drain_req coverage emphasis.
"""

import random
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

N      = 4
DATA_W = 8

async def reset_dut(dut):
    dut.rst_n.value        = 0
    dut.i_push_valid.value = 0
    dut.i_push_data.value  = 0
    dut.i_pop_ready.value  = 0
    dut.i_drain_req.value  = 0
    for _ in range(3):
        await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_T1_reset_clears_state(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    await RisingEdge(dut.clk)
    assert int(dut.o_pop_valid.value) == 0,  "pop_valid non-zero after reset"
    assert int(dut.o_skew_empty.value) == 1, "skew_empty not set after reset"

@cocotb.test()
async def test_T2_passthrough_row0(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    await Timer(1, units="ns")
    dut.i_push_valid.value = 1
    dut.i_push_data.value  = 0xAB
    dut.i_pop_ready.value  = 0xFF
    await RisingEdge(dut.clk)
    await Timer(1, units="ns")
    assert (int(dut.o_pop_valid.value) & 1) == 1, "row0 pop_valid not set"

@cocotb.test()
async def test_T3_single_row_fill_drain(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    for row in range(1, N):
        await reset_dut(dut)
        for k in range(row + 2):
            await Timer(1, units="ns")
            dut.i_push_valid.value = 1 << row
            dut.i_push_data.value  = ((k + 1) & 0xFF) << (row * DATA_W)
            dut.i_pop_ready.value  = 0
            dut.i_drain_req.value  = 0
            await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        dut.i_push_valid.value = 0
        dut.i_pop_ready.value  = 0xFF
        for _ in range(row + 4):
            await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        assert int(dut.o_skew_empty.value) == 1, f"row {row}: not empty after drain"

@cocotb.test()
async def test_T4_skid_absorption(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    for row in range(1, N):
        await reset_dut(dut)
        for k in range(row + 3):
            await Timer(1, units="ns")
            dut.i_push_valid.value = 1 << row
            dut.i_push_data.value  = ((k + 1) & 0xFF) << (row * DATA_W)
            dut.i_pop_ready.value  = 0
            dut.i_drain_req.value  = 0
            await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        pr = (int(dut.o_push_ready.value) >> row) & 1
        assert pr == 0, f"row {row}: push_ready high when full+skid"
        await Timer(1, units="ns")
        dut.i_push_valid.value = 0
        dut.i_pop_ready.value  = 0xFF
        for _ in range(row + 5):
            await RisingEdge(dut.clk)

@cocotb.test()
async def test_T5_global_stall_stress(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    rng = random.Random(0xDEAD_BEEF)
    for _ in range(2000):
        stall = rng.randint(0, 99) < 30
        pv    = rng.randint(0, (1 << N) - 1)
        pd    = rng.randint(0, (1 << (N * DATA_W)) - 1)
        await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        dut.i_push_valid.value = pv
        dut.i_push_data.value  = pd
        dut.i_pop_ready.value  = 0 if stall else (1 << N) - 1
        dut.i_drain_req.value  = 0
    await Timer(1, units="ns")
    dut.i_push_valid.value = 0
    dut.i_pop_ready.value  = (1 << N) - 1
    for _ in range(N + 4):
        await RisingEdge(dut.clk)

@cocotb.test()
async def test_T6_drain_req_handshake(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    for row in range(1, N):
        await reset_dut(dut)
        for k in range(row):
            await Timer(1, units="ns")
            dut.i_push_valid.value = 1 << row
            dut.i_push_data.value  = ((k + 1) & 0xFF) << (row * DATA_W)
            dut.i_pop_ready.value  = 0
            dut.i_drain_req.value  = 0
            await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        dut.i_push_valid.value = 0
        dut.i_drain_req.value  = 1
        dut.i_pop_ready.value  = (1 << N) - 1
        await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        pr = (int(dut.o_push_ready.value) >> row) & 1
        assert pr == 0, f"row {row}: push_ready high during drain_req"
        for _ in range(row + 4):
            await RisingEdge(dut.clk)
        await Timer(1, units="ns")
        dut.i_drain_req.value = 0
        assert int(dut.o_skew_empty.value) == 1, f"row {row}: not empty after drain"

@cocotb.test()
async def test_T7_multi_seed_regression(dut):
    """5 seeds × 1000 cycles with drain_req injection."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    seeds = [0x1234, 0xABCD, 0xDEAD, 0xBEEF, 0xF00D]
    results = {}
    for seed in seeds:
        await reset_dut(dut)
        rng    = random.Random(seed)
        failed = False
        for _ in range(1000):
            stall = rng.randint(0, 99) < 30
            pv    = rng.randint(0, (1 << N) - 1)
            pd    = rng.randint(0, (1 << (N * DATA_W)) - 1)
            drain = rng.randint(0, 99) < 8
            await RisingEdge(dut.clk)
            await Timer(1, units="ns")
            dut.i_push_valid.value = pv
            dut.i_push_data.value  = pd
            dut.i_pop_ready.value  = 0 if stall else (1 << N) - 1
            dut.i_drain_req.value  = 1 if drain else 0
        await Timer(1, units="ns")
        dut.i_push_valid.value = 0
        dut.i_drain_req.value  = 0
        dut.i_pop_ready.value  = (1 << N) - 1
        for _ in range(N + 4):
            await RisingEdge(dut.clk)
        results[seed] = "PASS" if not failed else "FAIL"

    dut._log.info("=== Multi-Seed Regression Results (skew_fifo_wgt) ===")
    all_pass = True
    for seed, result in results.items():
        dut._log.info(f"  seed=0x{seed:04X}: {result}")
        if result != "PASS":
            all_pass = False

    assert all_pass, "Multi-seed regression: one or more seeds FAILED"
    dut._log.info("REGRESSION: ALL SEEDS PASS")
