# μArch Spec — `bank_rd_mux_act` and `bank_rd_mux_wgt`

- Upstream: architecture.md §3.9
- Iron: REQ-F-008

## 1. Purpose

1-cycle pipeline register between SRAM bank read data output and skew FIFO push
input. Decouples SRAM read latency from FIFO push timing.

Despite the name "mux", the actual μArch is a **per-lane registered pipeline
stage** with valid propagation — there is no actual MUXing at this level (the
1-row↔1-bank structural mapping means each lane reads its own dedicated bank).

## 2. Sub-block Decomposition

Single-block; just per-lane FF.

```d2
direction: down

bank_rd_mux: "bank_rd_mux_{act,wgt} (top)" {
  per_lane_reg: "per_lane_data_reg[15:0] (8b FF each)" {shape: rectangle}
  per_lane_valid: "per_lane_valid_reg[15:0] (1b FF each)" {shape: rectangle}
}
```

Note: act version uses 8-bit data; wgt version uses 8-bit data. Both
instantiate from same parameterized module with `DATA_W=8`.

## 3. Clock Domain

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| Pipeline FFs | sys_clk | sys_rst_n |

## 4. Protocol Assignment

| Interface | Protocol |
|-----------|----------|
| `sram_bank.o_rdata[k]` → input | level, 1-cyc pipelined |
| `o_data[k]` → skew_fifo push | level + valid |

## 5. Storage Inventory

| Item | Bits | Type |
|------|------|------|
| Data registers (16 × 8) | 128 | FF |
| Valid registers (16) | 16 | FF |
| **Total per instance** | **144** | FF |

Two instances (act, wgt): 288 bits total. Per policy, FF is correct (well below 256-bit threshold).

## 6. Signal Naming

`clk, rst_n, i_rdata[15:0][7:0], i_rvalid[15:0], o_data[15:0][7:0], o_valid[15:0]`.

## 7. REQ Traceability

| REQ | Section |
|-----|---------|
| REQ-F-008 | §1 valid pipelining |
