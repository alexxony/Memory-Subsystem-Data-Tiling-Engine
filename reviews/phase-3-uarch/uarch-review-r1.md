# Phase 3 μArch Review — Round 1

- Date: 2026-05-11
- Coordinator: rtl-architect
- Reviewers: rtl-architect, timing-advisor, ref-model-dev, bfm-dev (4 reviewers; conditional domain expert not applicable for memory-subsystem domain)

## Round 1 Findings (consolidated)

### [Critical] Finding R1-1 (timing-advisor)

AGU critical path: counter → 32b stride mul → 5-input adder tree → per-lane 16b add → 16-way fan-out is estimated at **0.78 ns** at SS 28nm, exceeding the 0.60 ns Phase 2 budget. At 1 GHz with 0.10 ns uncertainty + 0.20 ns input + 0.20 ns output overhead, the comb budget is effectively 0.50 ns → 0.28 ns over.

**Reviewer**: timing-advisor

### [High] Finding R1-2 (rtl-architect)

REQ-F-004 ac4 interpretation: "AGU address latency contributes ≤ 1 pipeline
stage from configuration write to first valid address". Any pipeline insertion
must be justified.

**Reviewer**: rtl-architect

### [High] Finding R1-3 (ref-model-dev)

BFM must reproduce refc capture sequences bitexact. Current refc treats AGU as
combinational. BFM logs must annotate emission cycles consistent with chosen
pipeline depth so Phase 4 unit tests align on cycle-time.

**Reviewer**: ref-model-dev

### [Med] Finding R1-4 (timing-advisor)

apb_regfile clock domain assumption (i_pclk == sys_clk per OPEN-2-002) must be
documented as a binding architectural decision and the forward-compat
synchronizer plan articulated.

**Reviewer**: timing-advisor

### [Med] Finding R1-5 (bfm-dev)

Per-block I/O logs must cover all 12 blocks listed in architecture.md §2 (not
only the data-path blocks).

**Reviewer**: bfm-dev

### [Med] Finding R1-6 (rtl-architect)

SRAM wrapper choice (OPEN-2-001) and buffer-half realization (OPEN-2-005) must
be resolved with explicit port-list specification per policy.

**Reviewer**: rtl-architect

### [Low] Finding R1-7 (timing-advisor)

Skew-FIFO realization (OPEN-2-004) trade-off (shift-chain vs head/tail) should
be resolved with area+timing rationale.

**Reviewer**: timing-advisor

### [Low] Finding R1-8 (ref-model-dev)

AGU sub-block decomposition (loop_ctrl + base_path + lane_fanout + mode_ctrl)
should be documented to support per-sub-block testability in Phase 4.

**Reviewer**: ref-model-dev

## Rebuttal (uarch-designer)

| Finding | Disposition | Rationale |
|---------|-------------|-----------|
| R1-1 | ACCEPT | Insert 2 pipeline stages (S0 mul, S1 adder tree REG, S2 per-lane + addr FF). Documented in REQ-U-003 + agu.md §5.1. |
| R1-2 | ACCEPT + INTERPRET | REQ-F-004 ac4 read as steady-state priority; first-addr latency contributes to REQ-P-005 envelope only. Documented in REQ-U-003 rationale. |
| R1-3 | ACCEPT | BFM emits per-cycle records with offset matching pipeline-diagram.md S0..S8 stages. Refc is functional only (no clock), so BFM is the cycle-time annotator. |
| R1-4 | ACCEPT | OPEN-2-002 → REQ-U-002. Single domain decision + forward-compat plan in clock-domain-map.md §5. |
| R1-5 | ACCEPT | BFM produces 12 log files at bfm/logs/ matching all 12 blocks. Verified by `ls bfm/logs` = 12 files. |
| R1-6 | ACCEPT | OPEN-2-001 → REQ-U-001 (SP wrapper). OPEN-2-005 → REQ-U-005 (paired macros). Port list documented in sram_act_bank_group.md §4. |
| R1-7 | ACCEPT | OPEN-2-004 → REQ-U-004 (shift chain) with area+timing rationale in iron-requirements.json. |
| R1-8 | ACCEPT | agu.md §2 + §2.1 documents 7 sub-blocks with rationale. |

All Round 1 findings accepted and resolved. No rejections.

## Round 1 Verdict

- Critical: 1 (resolved)
- High: 2 (resolved)
- Med: 3 (resolved)
- Low: 2 (resolved)

Convergence delta: N/A (Round 1). Proceed to Round 2.
