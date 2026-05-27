# Test Plan — tiling_engine_top

Upstream: docs/phase-3-uarch/tiling_engine_top.md; integration of all 11 blocks.

## Smoke
- Reset propagation: sys_rst_n release → all child blocks in idle within 4 cycles.
- Clock connectivity: all u_* blocks wired to sys_clk.
- APB write/read smoke: write CTRL.enable=1, read STATUS.
- tile_start pulse → tile_done assertion sequence (loopback with dummy SA edge).

## AC
- REQ-U-002.AC-1: i_pclk = sys_clk in top instantiation.
- REQ-F-011: full reset → idle within 4 cycles.

## Coverage
- Top-level integration smoke (pass/fail).
