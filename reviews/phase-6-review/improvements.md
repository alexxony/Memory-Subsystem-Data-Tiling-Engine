# Phase 6 Improvement Recommendations

- Date: 2026-05-31
- Author: Phase 6 Improvement Analyst
- Inputs: CC1-corrected `code-review.md`, `design-review.md`, Phase 4/5 verdicts
- Severity/scoring taxonomy: shared canonical (HIGH/MEDIUM/LOW)

## 1. Deduplicated Finding Inventory

All findings collected and merged across Wave 1 reviews (CR-* from code-review, DR-* from design-review). Duplicates merged.

| ID | Finding | Source | Severity | Class |
|----|---------|--------|----------|-------|
| F1 | Empty `if (i_psel) begin end` dead code | CR-1 | MEDIUM | Maintainability |
| F2 | AGU 5-level carry-cascade nesting | CR-2, DR-debt | MEDIUM | Maintainability |
| F3 | AGU S1 gate/pipeline alignment implicit | CR-3 | MEDIUM | Maintainability |
| F4 | Drain-counter magic `15` literal | CR-4, DR-2 | LOW | Maintainability |
| F5 | bank_rd_mux act/wgt duplication (intentional) | CR-5, DR-3 | LOW | Design choice |
| F6 | `sram_sp` RDW=0 contract undocumented | CR-6 | LOW | Maintainability |
| F7 | Combinational backpressure path STA confirmation | DR-1 | MEDIUM | Timing (verify) |

No functional/HIGH-severity findings. F5 is a documented intentional choice (not debt).

## 2. Impact × Effort Matrix (4-quadrant)

```
        LOW EFFORT                 HIGH EFFORT
  H  ┌────────────────────────┬────────────────────────┐
  I  │  QUICK WINS            │  MAJOR PROJECTS         │
  G  │  F1 remove dead code   │  F2 refactor AGU cascade│
  H  │  F4 localparam drain   │     (helper fn / table) │
     │  F7 STA timing check*  │                         │
  I  ├────────────────────────┼────────────────────────┤
  M  │  FILL-INS              │  THANKLESS              │
  P  │  F3 add gate comment/  │  (none)                 │
  A  │     assertion          │                         │
  C  │  F6 document RDW       │                         │
  T  │  F5 (no-op: documented)│                         │
  L  └────────────────────────┴────────────────────────┘
```
\* F7 is low-effort to *run* (synthesis STA), high-impact if it fails (re-pipeline). Placed top-left as a must-do verification, not a code change.

## 3. Prioritized Recommendations

### Quick Wins (do now — low effort, clear value)

**QW-1 (F1) — Remove dead code.** `apb_regfile.sv:150-151` delete `if (i_psel) begin end`.
- WHERE: `rtl/apb_regfile/apb_regfile.sv:150-151`
- WHAT: delete the empty conditional
- HOW: Edit out the 2 lines; re-lint. Zero functional change → `rtl-verify-waiver` eligible.

**QW-2 (F4) — Name the drain margin.** Replace literal `15`.
- WHERE: `rtl/tile_ctrl_fsm/tile_ctrl_fsm.sv:39,87`
- WHAT: add `localparam int L_PIPE_FLUSH = 15;` (= AGU 3-stage + mux + SA-edge margin) and use `L_DRAIN_W'(2*N + L_PIPE_FLUSH)`
- HOW: 1 localparam + 1 expression edit; re-run integration sweep to confirm identical cycle counts.

**QW-3 (F7) — Confirm combinational backpressure timing in synthesis.**
- WHERE: path `skew_fifo.skid_vld_q → agu.stall → agu.o_*_addr_valid`
- WHAT: verify the reg→comb→comb→reg path closes at 1 GHz / TSMC28 SS
- HOW: run P5B/`rtl-synth-check` STA; if it fails, insert a registered-stall pipeline (re-introduces 1-cycle slip → would need skid re-sizing). **This is the only item with tape-out risk; it is a verification, not a known defect.**

### Fill-Ins (do when touching the file)

**FI-1 (F3) — Document AGU gate alignment.** Add a comment + optional SVA at `agu.sv:235-238` cross-referencing `agu.md §9.3` (WS weight gate ↔ S1 base register cycle alignment).

**FI-2 (F6) — Document SP RDW contract.** Add a header note in `sram_sp.sv` stating read-during-write returns 0 (safe only under the disjoint ping-pong invariant).

### Major Projects (next iteration, optional)

**MP-1 (F2) — Refactor AGU carry cascade.** Replace the 5-level nested WS/OS cascade (`agu.sv:103-149`) with a carry-chain helper function or a per-mode loop-order table. Improves maintainability and eases future loop-axis additions. Requires full equivalence re-verification (formal/regression) — treat as a `rtl-review-refactor` task, not a casual edit.

### No Action

**NA-1 (F5) — bank_rd_mux duplication.** Intentional (independent act/wgt I/O contracts). Documented in design-note M5/M8. Revisit only if act/wgt are proven permanently identical.

## 4. Long-Term Roadmap

| Phase | Items | Goal |
|-------|-------|------|
| **A — Immediate (pre-tape-out)** | QW-1, QW-2, QW-3 | Clean dead code, parametrize drain, **confirm STA timing closure** |
| **B — Next iteration** | FI-1, FI-2, MP-1 | Document subtle contracts; refactor AGU cascade with equivalence proof |
| **C — Future / scope-dependent** | DMA integration, async-APB CDC, triple-buffering, 5th loop axis | Only if SoC integration or workload demands; each is a design-level change requiring re-verification |

## 5. Traceability (every recommendation → a finding)

| Recommendation | Traces to | Origin review |
|----------------|-----------|---------------|
| QW-1 | F1 | CR-1 |
| QW-2 | F4 | CR-4 / DR-2 |
| QW-3 | F7 | DR-1 |
| FI-1 | F3 | CR-3 |
| FI-2 | F6 | CR-6 |
| MP-1 | F2 | CR-2 / DR-debt |
| NA-1 | F5 | CR-5 / DR-3 |

100% of recommendations trace to a recorded finding. No orphan recommendations.

## 6. Summary

- Quick wins: **3** (QW-1, QW-2, QW-3)
- No HIGH-severity or functional findings.
- The single tape-out-relevant item (QW-3) is a synthesis-STA confirmation of an already-functionally-correct path, not a defect.
- All other items are maintainability polish safely deferrable to Phase B.

## Consistency Check 2 Log
- Date: 2026-05-31
- Items checked: 6 (narrative coherence, traceability, completeness, terminology, no contradictions, diagram consistency)
- Inconsistencies found: 0
- Corrections applied: none — every recommendation already traces to a Wave 1 finding (§5), severity taxonomy matches code-review/design-review, and the F7/DR-1 timing-watch framing is consistent with the design-note appendix A.7 and sign-off. Verified against all 4 deliverables.
