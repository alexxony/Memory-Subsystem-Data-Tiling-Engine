# Test Plan — sram_out_bank_group

Upstream: docs/phase-3-uarch/sram_out_bank_group.md; REQ-F-001, REQ-F-009, REQ-F-010, REQ-A-003.

## ECP
- Write source: SA south edge (compute) vs fill_drain (read).
- WIDTH=32, DEPTH=65536.

## BVA
- Output address: {0, 16'hFFFF}; data {32'h0, 32'hFFFF_FFFF, partial sum patterns}.

## DT
Same compute/fill swap pattern as act/wgt; ACC_W=32.

## AC
- REQ-F-009 SP 1RW.
- REQ-F-010: 16 col-banks ping-pong.
- REQ-U-001/REQ-U-005 same as act.

## Coverage
- Line ≥60%; cg: bank_idx × buf_half × {R,W}.
