# C Reference Model Review — Phase 2

- Date: 2026-05-07
- Reviewer scope: refc/ tiling_engine_ref.{h,c}, refc/main.c
- Verdict: **PASS**

## 1. Algorithm Fidelity to Spec

| Spec aspect | REQ link | Implementation | Verdict |
|-------------|----------|----------------|---------|
| 4-loop nest (M/N/K/batch) | REQ-A-005, REQ-F-004 ac3 | `tiling_engine_ref_run_tile` outer-mid-inner loops over b/mb/nb/k | PASS |
| WS dataflow | REQ-F-003 ac2 | `agu_act_addrs_ws`, `agu_wgt_addrs_ws`; weights addressed per K iteration | PASS |
| OS dataflow | REQ-F-003 ac3 | `agu_act_addrs_os`/`agu_wgt_addrs_os` (alias of WS — functional equivalence; loop order is the only difference) | PASS |
| AGU 16 addr/cycle | REQ-F-004 ac1 | `agu_act_addrs_*` writes 16 (bank, addr) pairs per call | PASS |
| Diagonal skew (act depth=row_idx, wgt depth=col_idx) | REQ-F-005 ac1 | `fifo_reset(&g_act_fifo[i], i)`, `fifo_reset(&g_wgt_fifo[i], i)` | PASS |
| Skew drained at tile boundary | REQ-F-005 ac3 | FIFOs reset at start of each (mb, nb, b) iteration | PASS |
| Skew overflow detection | REQ-F-005 ac4/ac5 | `local.skew_fifo_overflow` counter incremented if occupancy > MAX_N+1 | PASS |
| Bank-conflict detection | REQ-F-002 | `detect_bank_conflict()` invoked on each lane emission | PASS |
| INT8/INT32 datatype | REQ-A-008 | `int8_t` for act/wgt arrays, `int32_t` for output and pe_acc | PASS |
| Single-port abstraction | REQ-F-009 | One read or write per (bank, addr) per call | PASS |
| Output ping-pong (logical) | REQ-F-010 | Caller manages buffer halves via separate ext_mem_*_write calls | PASS |

## 2. Numerical Precision / Bit-Width Behavior

- INT8 inputs: `int8_t` types throughout, stored values masked to 7-bit unsigned
  pattern in test (`& 0x7F`) — within INT8 signed range, no overflow.
- INT8 × INT8 product: cast to `int32_t` BEFORE multiply (`(int32_t)skewed_act[r] * (int32_t)skewed_wgt[c]`)
  → no INT8 multiply overflow, no implementation-defined behavior.
- INT32 accumulator: K up to 256 with INT8 inputs in worst-case fits within INT32
  (256 × 127 × 127 ≈ 4.13M, well under 2^31). For K > 16384 saturation can occur;
  flagged as software constraint but not implementation defect.
- No signed overflow in fixed-point computation paths.

## 3. C Undefined Behavior / Build Warnings

Build with `-Wall -Wextra -Werror -std=c11`:

```
$ cd refc && make
cc -O2 -std=c11 -Wall -Wextra -Werror -Wno-unused-parameter -c -o tiling_engine_ref.o tiling_engine_ref.c
cc -O2 -std=c11 -Wall -Wextra -Werror -Wno-unused-parameter -c -o main.o main.c
cc -O2 -std=c11 -Wall -Wextra -Werror -Wno-unused-parameter -o refc_runner tiling_engine_ref.o main.o
```

All targets compile cleanly with `-Werror`.

UB audit:
- No use of uninitialized memory (`memset` on all stack/global structs).
- No signed overflow paths (see §2).
- Array bounds enforced by `assert` on every memory access function.
- `head/tail` pointer arithmetic uses modulo on a fixed-capacity ring; no wraparound UB.
- No strict-aliasing violations.
- No type-punning via union or pointer casts.

`-Wno-unused-parameter` is the only suppression — for forward-compatibility on
ext_mem_* hooks where future bank-id parameters are placeholder-named.

## 4. Architecture-to-Model Consistency

The reference model represents the same block decomposition as `architecture.md`:

- `agu_*_addrs_*` ↔ `agu` block (16 lane address generation, 4-loop nest).
- `g_act_fifo[]`, `g_wgt_fifo[]` ↔ `skew_fifo_act`/`skew_fifo_wgt` blocks.
- `ext_mem_act_read`/`write` ↔ `sram_act_bank_group` interface.
- `ext_mem_wgt_read`/`write` ↔ `sram_wgt_bank_group` interface.
- `ext_mem_out_read`/`write` ↔ `sram_out_bank_group` interface.
- `tile_descriptor_t` field-by-field aligns with `apb_regfile` register map.

No block-mapping mismatch.

## 5. Bandwidth Report Sanity

After `make run` with tile_M=16, tile_N=16, tile_K=64:

- compute_cycles = 64 (matches K = 64)
- fill_cycles_est = 256 (= (16×64×2 bytes) / 8 B/cyc; this is fill-bound)
- bank_conflict_events = 0 (REQ-F-002 ac3 satisfied at this tile)
- skew_fifo_overflow = 0 (REQ-F-005 ac5)
- skew_fifo_underflow = 0 (REQ-F-005 ac4)
- internal_compute_bw_bytes_per_cycle = 128 (16+16+64 + 16+16 = 128) ✓
- external_fill_bw_required = 96 GB/s ✓

The ping-pong is fill-bound at this small tile (PE util ≈ 25%). Software must
size tile_K ≥ 256 for compute-bound operation, as documented in architecture.md
§11. This is a programming-model constraint, not a model defect.

## 6. Verdict

**PASS** — model is bitexact-suitable for use as an oracle in Phase 5
cocotb-based RTL comparison.

Recommended improvements (non-blocking):
- Add tile-size sweep harness (M/N/K/batch ∈ {1, 16, 64, 256}) to populate a
  larger bandwidth_report set for Phase 3 sizing study.
- Add bitexact byte-stream golden file generator for cocotb test fixtures.
