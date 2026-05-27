# μArch Spec — `buffer_toggle`

- Upstream: architecture.md §3.10
- Iron: REQ-F-001, REQ-F-010, REQ-F-011

## 1. Purpose

1-bit ping-pong index generator. Two state registers:
- `compute_buf_idx_q` (toggles on tile_done, drives compute-side SRAM bank port mux)
- `fill_buf_idx_q` (toggles on fill_done, drives fill-side port mux)

## 2. Sub-block Decomposition

Single-block toggle generator.

## 3. State

| Register | Width | Reset | Toggle source |
|----------|-------|-------|----------------|
| compute_buf_idx_q | 1 | 1'b0 | tile_ctrl_fsm.o_buffer_toggle_pulse |
| fill_buf_idx_q | 1 | 1'b1 | sram_fill_interface fill_done |

Reset values (0, 1) ensure fill starts on the *opposite* half from compute → ping-pong starts correctly.

## 4. Clock Domain

| Sub-block | Domain | Reset |
|-----------|--------|-------|
| toggle FFs | sys_clk | sys_rst_n |

## 5. Protocol

| Interface | Protocol |
|-----------|----------|
| tile_ctrl_fsm → toggle pulse | pulse (1 cyc) |
| fill agent → fill_done pulse | pulse (1 cyc, sync to sys_clk) |
| o_compute_buf_idx, o_fill_buf_idx | level fan-out |

## 6. Storage Inventory

| Item | Bits | Type |
|------|------|------|
| compute_buf_idx_q | 1 | FF |
| fill_buf_idx_q | 1 | FF |
| **Total** | **2** | FF |

## 7. Signal Naming

`clk, rst_n, i_compute_toggle, i_fill_done, o_compute_buf_idx, o_fill_buf_idx`.

## 8. REQ Traceability

| REQ | Section |
|-----|---------|
| REQ-F-001 | §3 ping-pong toggle |
| REQ-F-010 | §3 output buffer toggle |
| REQ-F-011 | §3 reset (0, 1) |
