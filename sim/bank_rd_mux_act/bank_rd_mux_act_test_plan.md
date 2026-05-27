# Test Plan — bank_rd_mux_act (and bank_rd_mux_wgt)

Upstream: docs/phase-3-uarch/bank_rd_mux.md; REQ-F-008.

## ECP
- per-lane valid input: {0..15} active lanes.
- data values varied.
- Reset clears registered valid.

## BVA
- rdata = {8'h00, 8'hFF}; valid={0,1}.

## DT
| i_rvalid[k] | o_valid[k] (next cyc) | o_data[k] (next cyc) |
|---|---|---|
| 0 | 0 | (don't care) |
| 1 | 1 | i_rdata[k] (registered) |

## AC
- REQ-F-008: 1-cycle pipeline reg with valid propagation.

## Coverage
- Line ≥60%; cg: per-lane valid coverage.
