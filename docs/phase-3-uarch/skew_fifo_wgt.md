# μArch Spec — `skew_fifo_wgt`

Identical structure to `skew_fifo_act` but per-column (col-banks → SA north edge).

- Upstream: architecture.md §3.8
- Iron: REQ-F-005, REQ-F-008, REQ-A-011

## Differences from skew_fifo_act

- Lane index k corresponds to SA column k.
- Depth-per-column same pattern: col i has depth i.
- Push source: `bank_rd_mux_wgt` lane k.
- Pop destination: `o_wgt_data[k]` to SA north edge.

All other μArch details (shift chain, drain, storage, protocol, status) match `skew_fifo_act.md` §3-§10.

## REQ Traceability

Same as skew_fifo_act with REQ-U-004 applied.
