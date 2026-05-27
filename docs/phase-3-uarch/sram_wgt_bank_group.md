# μArch Spec — `sram_wgt_bank_group`

Identical μArch to `sram_act_bank_group` except indexed by SA column (col-banks).

- Upstream: architecture.md §3.5
- Iron: REQ-F-001, REQ-F-002, REQ-F-009, REQ-A-003, REQ-A-004

## Differences from sram_act_bank_group

- Lane mapping: bank k ↔ SA column k (not row k).
- Address driven by `agu.o_wgt_addr[k]`.
- Read data path: `sram_wgt_bank_group → bank_rd_mux_wgt → skew_fifo_wgt`.

All other μArch details (paired SP SRAM macros, port mux, banking, storage
inventory, port list) match `sram_act_bank_group.md` §3-§9.

## REQ Traceability

Same set as sram_act_bank_group: REQ-F-001, REQ-F-002, REQ-F-009, REQ-A-003, REQ-A-004, REQ-U-001, REQ-U-005.
