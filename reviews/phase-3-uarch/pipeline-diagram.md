# Pipeline Diagram — Phase 3 μArch

## Steady-State Compute Pipeline (S_COMPUTE)

```mermaid
flowchart LR
  S0[S0: agu_loop_ctrl counter + stride mul] -->|"l_i x s_i (32b)"| S1[S1: agu_base_path adder tree REG]
  S1 -->|"scalar_base_addr (16b)"| S2[S2: agu_lane_fanout per-lane add + addr FF]
  S2 -->|"16x addr (16b)"| S3[S3: sram_bank read 1cyc]
  S3 -->|"16x rdata (8b)"| S4[S4: bank_rd_mux pipeline reg]
  S4 -->|"16x data + valid"| S5[S5: skew_fifo push then pop +i cycles"]
  S5 -->|"16x 8b + valid/ready"| S6[S6: SA west/north edge consume]
  S6 --> S7[S7: SA produce result +N cycles externally]
  S7 -->|"16x 32b + valid"| S8[S8: sram_out write 1cyc"]

  S5 -.->|"stall via skew_full"| S0
  S6 -.->|"backpressure: i_act_ready=0"| S5
```

## Stage Latency Summary

| Stage | Block | Cycles | Comb path budget |
|-------|-------|--------|------------------|
| S0    | agu_loop_ctrl + agu_base_path.mul | 1 | 0.40 ns |
| S1    | agu_base_path.adder_tree | 1 | 0.45 ns |
| S2    | agu_lane_fanout.per_lane | 1 | 0.30 ns |
| S3    | sram_bank read | 1 | n/a (SRAM macro) |
| S4    | bank_rd_mux pipeline | 1 | 0.40 ns |
| S5    | skew_fifo (variable per row i) | 0..15 | 0.20 ns per stage |
| S6    | SA edge consume (external) | 0 | n/a |
| S7    | SA produce (external) | N=16 | n/a |
| S8    | sram_out write | 1 | n/a |

## First-Tile Latency Decomposition (REQ-P-005)

```
tile_start → S_CONFIGURE (1 cyc) → S_FILL_WAIT (≤fill_BW) → S_COMPUTE
                                                              |
                                                              v
agu_active=1 → S0..S2 fill (3 cyc) → first SRAM addr emitted
              → S3 SRAM read (1 cyc) → S4 mux (1 cyc) → S5 skew (variable, 0..15)
              → first SA-edge byte consumed

Total first-byte latency (assuming fill complete):
  = 1 (S_CONFIGURE) + 3 (AGU pipe fill) + 1 (SRAM) + 1 (mux) + i (skew row i)
  = 6 + row_idx cycles for row i ∈ [0..15]
  = worst case row 15: 21 cycles
```

REQ-P-005 envelope: `tile_size_bytes / fill_bw + 2N + max_skew` = (workload-dependent) + 32 + 15 = 47+ cycles → comfortably within budget.

## Steady-State Throughput

After pipeline fill, AGU emits 16 addr/cycle continuously → 16 SA-edge bytes/cycle per edge → 256 GMAC/s at 1 GHz → REQ-P-001 ≥95% PE utilization achievable when tile_compute_cycles ≥ tile_fill_cycles (programming-model constraint per architecture.md §11).

## Tile Transition (REQ-P-003: 0-cycle gap)

```mermaid
sequenceDiagram
  participant FSM as tile_ctrl_fsm
  participant BT as buffer_toggle
  participant AGU as agu
  Note over AGU: tile_i AGU S_COMPUTE ends
  FSM->>FSM: i_agu_last_addr -> S_DRAIN
  Note over FSM: drain skew + PE pipe
  FSM->>FSM: drain_count==0 & skew_empty -> S_DONE
  FSM->>BT: o_buffer_toggle_pulse
  BT->>AGU: compute_buf_idx flips
  FSM->>FSM: S_DONE -> S_IDLE (1 cyc)
  Note over FSM: i_tile_start asserted (next tile) -> S_CONFIGURE
  FSM->>AGU: o_agu_tile_start
  Note over AGU: tile_i+1 first addr emit (after AGU pipe fill = 3 cyc, but no PE-cycle gap since previous drain absorbed pipe-empty period)
```

Gap measurement (REQ-P-003): cycles between (tile_done of i) and (first PE input strobe of i+1) = 0, achieved by pre-buffering the next tile in the alternate ping-pong half and overlapping AGU pipe-fill with the previous tile's drain.
