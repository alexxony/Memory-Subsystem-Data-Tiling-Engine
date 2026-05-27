# μArch Spec — `sram_act_bank_group`

- Upstream: architecture.md §3.4
- Iron: REQ-F-001, REQ-F-002, REQ-F-009, REQ-A-003, REQ-A-004

## 1. Purpose

16 row-banks, double-buffered, INT8 wide. Holds activation tiles.

## 2. Sub-block Decomposition

```d2
direction: down

sram_act_bank_group: "sram_act_bank_group (top)" {
  bank_array: "16x sram_act_bank instance (each: 2 paired SP macros)" {shape: rectangle}
  port_mux: "compute/fill port mux per bank (1-deep)" {shape: rectangle}
}
```

Per bank `i`:
- Two physical SP SRAM macros: `u_act_bank_i_bufA` and `u_act_bank_i_bufB`
- A 1-cycle 2:1 port mux selects compute-side vs fill-side based on
  `buffer_toggle.compute_buf_idx` (compute reads bufA when idx=0, bufB when idx=1)
  and `buffer_toggle.fill_buf_idx` (fill writes the opposite half).

## 3. OPEN-2-001 & OPEN-2-005 Resolution

### OPEN-2-005: Buffer-half realization — **PAIRED MACROS**

Decision: 2 physical SRAM macros per bank (32 total per group), each 64 KiB × 8 b.

Rationale:
- 28nm SRAM compilers typically max single SP macro at ~16-64 KB; 128 KB
  (depth-doubled) likely splits internally anyway, gaining no area but adding
  address-MSB mux complexity.
- Per-bank 2:1 read port mux is a 2-input MUX, area ≈ 16 GE — negligible.
- Cleaner port partitioning: compute and fill operate on entirely independent
  macros → simpler timing analysis, no logical address-MSB checks.

Logged as REQ-U-005 (resolves OPEN-2-005).

### OPEN-2-001: SRAM wrapper variant — **SP (single-port 1RW)**

Decision: SP wrapper per macro (1RW = 1 read OR 1 write per cycle).

Rationale:
- Each macro is dedicated to either compute-read XOR fill-write during a given
  tile (ping-pong guarantees disjoint access). No concurrent read+write on the
  same macro ever occurs.
- SP is the smallest macro variant (~50% area of TP). REQ-F-009 ac1 explicitly
  requires 1RW.

Logged as REQ-U-001 (resolves OPEN-2-001).

## 4. SRAM Wrapper Interface (mandatory per policy)

**Per macro `u_act_bank_{i}_buf{A|B}`** (16 banks × 2 halves = 32 macros):

| Parameter | Value |
|-----------|-------|
| Type | Single-port (SP), 1RW |
| DEPTH | 65536 |
| WIDTH | 8 |
| ADDR_W | $clog2(65536) = 16 |
| Read latency | 1 cycle (registered output) |

| Port | Direction | Width | Purpose |
|------|-----------|-------|---------|
| clk | in | 1 | sys_clk |
| i_ce | in | 1 | chip enable (active high) |
| i_we | in | 1 | write enable (active high, 0 = read) |
| i_addr | in | 16 | bank address |
| i_wdata | in | 8 | write data (fill path) |
| o_rdata | out | 8 | read data (1-cyc registered) |

Note: vendor SRAM compiler may use active-low `cs_n`/`we_n` — Phase 4 RTL
wrapper inverts as needed.

## 5. Banking Strategy

- 16 banks (1 row ↔ 1 bank) — structural zero-conflict (REQ-F-002).
- Each bank: 2 macros (bufA, bufB).
- Total: **32 macros** per `sram_act_bank_group`, total capacity 2 MiB.

## 6. Clock Domain Assignment

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| All SRAM macros + port mux | sys_clk | (SRAM macros have no functional reset — depend on `i_ce` gating after sys_rst_n) |

## 7. Protocol Assignment per Interface

| Interface | Protocol | Justification |
|-----------|----------|---------------|
| `agu.o_act_addr[k]` → bank `k` `i_addr` | always-valid, no handshake | AGU emits continuously in steady-state |
| `bank.o_rdata` → bank_rd_mux_act lane k | 1-cycle pipelined, valid-only | Read latency fixed |
| `sram_fill_interface` → bank `k` `i_wdata,i_addr,i_we` | per-bank addressable fill, valid/ready (`o_fill_ready`) | External fill agent backpressures via top-level handshake |

## 8. Storage Inventory

| Item | Per-bank | Total (16 banks) | Type |
|------|----------|------------------|------|
| Bank macro pair (A,B) | 64 KiB × 2 = 128 KiB | 2 MiB | SRAM macro (SP) |
| Compute/fill port mux | ~32 GE | ~512 GE | Combinational logic |
| Per-bank read-data 1-cyc pipeline reg | 8 b | 128 b | FF (note: located in bank_rd_mux_act, not here) |

## 9. REQ Traceability

| REQ | Section |
|-----|---------|
| REQ-F-001 (ping-pong) | §3 paired macros |
| REQ-F-002 (zero conflict) | §5 1-row-1-bank |
| REQ-F-009 (SP 1RW) | §3, §4 |
| REQ-A-003 (64 KiB/bank) | §4 DEPTH=65536 × 8b |
| REQ-A-004 (2-buffer) | §3 paired macros |
| REQ-U-001 (OPEN-2-001) | §3 |
| REQ-U-005 (OPEN-2-005) | §3 |
