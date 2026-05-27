# μArch Spec — `sram_out_bank_group`

- Upstream: architecture.md §3.6
- Iron: REQ-F-001, REQ-F-009, REQ-F-010, REQ-A-003

## 1. Purpose

Output result memory, 16 col-banks, double-buffered, INT32 (ACC_W=32) wide.

## 2. Sub-block Decomposition

Structural mirror of `sram_act_bank_group` but at 32-bit width.

Per bank `i`: paired SP macros, 64 KiB depth × 32 b width (= 256 KiB capacity per macro), total 16 banks × 2 halves × 256 KiB = **8 MiB total**.

## 3. SRAM Wrapper Interface

| Parameter | Value |
|-----------|-------|
| Type | SP, 1RW |
| DEPTH | 65536 |
| WIDTH | 32 |
| ADDR_W | 16 |
| Read latency | 1 cycle |

Ports: `clk, i_ce, i_we, i_addr[15:0], i_wdata[31:0], o_rdata[31:0]`.

## 4. Write/Read Asymmetry

Unlike act/wgt banks, the output bank has two write sources:
- **SA south edge** (`i_out_data[k]` per col k) — writes during S_COMPUTE accumulator commit
- **AGU drain** (`agu.o_out_addr[k]`) — drives the write address; data path is from SA

For OS mode: SA only writes when K-accumulation completes for (M,N) coordinate
(once per M·N pair). For WS mode: SA writes every K-iteration, partial sums
accumulated externally — but at our bank boundary this is one INT32 write per
(M,N,K) commit point, same data path.

Fill agent reads via `sram_fill_interface` to drain results.

## 5. OPEN-2-001/-005 Resolution

Same as act/wgt: paired SP macros (REQ-U-001, REQ-U-005). Macro size at 32-bit
width = 256 KiB × 32b → confirm with 28nm compiler that the macro can be cut
into 2× 128 KiB or 4× 64 KiB internally; Phase 4 RTL wrapper hides this with
banking parameter.

## 6. Clock Domain & Protocol

Same as sram_act_bank_group: sys_clk single domain. No CDC.

| Interface | Protocol |
|-----------|----------|
| `i_out_data[k] + i_out_valid[k]` → bank write port | valid + always-ready in steady state (`o_out_ready[k]=1`) |
| `agu.o_out_addr[k]` → bank write address | always-valid during S_COMPUTE/S_DRAIN |
| `sram_fill_interface` → bank read (drain) | per-bank addressable read |

## 7. REQ Traceability

| REQ | Section |
|-----|---------|
| REQ-F-001 | §2 paired macros |
| REQ-F-009 | §3 SP 1RW |
| REQ-F-010 | §2 16 col-banks ping-pong |
| REQ-A-003 | §3 64 KiB depth × 32 b width |
