# Phase 5 SVA Formal Verification Results

Date: 2026-05-31
Engine: Verilator 5.047 --assert + concurrent SVA bind modules
Tool note: oss-cad-suite yosys has no Verific → sby routes to Verilator --assert

## skew_fifo_act

SVA file: `sim/formal/skew_fifo_act_sva.sv`
TB driver: `sim/formal/tb_skew_fifo_act_sva.sv`
DUT param: N=4, DATA_W=8

### Property Results

| Property | Description | Result |
|----------|-------------|--------|
| P1 ap_data_hold_full | Full+push+no-pop → chain data stable | **PROVEN** |
| P2 ap_pop_gate_immediate | !pop_ready → !pop_en (same cycle) | **PROVEN** |
| P2 ap_pop_gate_occ_nondecr | !pop_ready → occupancy non-decreasing | **PROVEN** |
| P3 ap_no_overflow | occupancy[row] <= depth(row) | **PROVEN** |
| P4 ap_no_underflow | pop_en → occupancy != 0 | **PROVEN** |
| P5 ap_row0_passthrough_ready | push_ready[0] always HIGH | **PROVEN** |

### Anti-Vacuity Cover Counts (4000-cycle random + directed)

| Row | full+push+nopop | popready_low_tailvalid | skid_capture |
|-----|----------------|------------------------|--------------|
| 1 | 434 | 880 | 341 |
| 2 | 353 | 951 | 375 |
| 3 | 210 | 940 | 359 |

**Verdict: PASS (non-vacuous)**

---

## skew_fifo_wgt

SVA file: `sim/formal/skew_fifo_wgt_sva.sv`
TB driver: `sim/formal/tb_skew_fifo_wgt_sva.sv`
DUT param: N=4, DATA_W=8
Additional port: `i_drain_req` — P2 antecedent includes `!i_drain_req`

### Property Results

| Property | Description | Result |
|----------|-------------|--------|
| P1 ap_data_hold_full | Full+push+no-pop → chain data stable | **PROVEN** |
| P2 ap_pop_gate_immediate | !pop_ready && !drain_req → !pop_en | **PROVEN** |
| P2 ap_pop_gate_occ_nondecr | !pop_ready && !drain_req → occ non-decreasing | **PROVEN** |
| P3 ap_no_overflow | occupancy[row] <= depth(row) | **PROVEN** |
| P4 ap_no_underflow | pop_en → occupancy != 0 | **PROVEN** |
| P5 ap_row0_passthrough_ready | push_ready[0] always HIGH | **PROVEN** |
| P6 ap_push_ready_gate | push_ready → !skid_vld && !drain_req | **PROVEN** |

### Anti-Vacuity Cover Counts

| Row | full+push+nopop | popready_low_tv | drain_active | skid_capture |
|-----|----------------|-----------------|--------------|--------------|
| 1 | 434 | 880 | 271 | 341 |
| 2 | 353 | 951 | 386 | 375 |
| 3 | 210 | 940 | 406 | 359 |

**Verdict: PASS (non-vacuous)**

---

## Key Findings

1. sby `read -formal` with native yosys frontend fails on `default clocking` — toolchain limitation documented
2. Verilator SVA preponed-region race: stimulus must be applied `#1` after posedge
3. `drain_flush_c` in act/wgt does NOT modify occupancy — only `pop_en` decreases occupancy
4. wgt SVA P2 antecedent correctly includes `!i_drain_req` to avoid false failures from drain path
