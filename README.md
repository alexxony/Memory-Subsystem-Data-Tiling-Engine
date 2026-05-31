# Memory Subsystem & Data Tiling Engine

> Systolic Array가 '심장'이라면, 데이터가 끊임없이 흐르게 하는 '혈관'을 설계한다.

온칩 SRAM에서 Systolic Array로 데이터를 효율적으로 공급하는 **Tiling Engine** RTL 설계 프로젝트.  
Phase 1(Spec) → Phase 6(Design Review) 전 파이프라인을 완주하고 **Tape-out Ready Sign-off**를 획득했다.

---

## 핵심 설계 목표

| 목표 | 구현 |
|------|------|
| **Double Buffering** | Ping-pong buffer toggle로 연산↔전송 동시 처리, Array 가동률 극대화 |
| **Bank Conflict 해결** | `bank_rd_mux_act` / `bank_rd_mux_wgt` — 다중 PE 동시 접근 시 충돌 방지 |
| **Data Reuse (WS/OS)** | AGU(Address Generation Unit) — Weight Stationary / Output Stationary 모드 지원 |
| **Skew FIFO** | Shift-register delay chain으로 SA 각 행(row)에 정확한 사이클 오프셋 공급 |
| **Backpressure** | Elastic skid buffer + 조합 논리 stall — 1-cycle slip 없는 same-cycle freeze |

---

## 아키텍처 개요

```
         APB Config Bus
              │
         ┌────▼─────────────────────────────────────────┐
         │            tiling_engine_top                  │
         │                                               │
         │  ┌──────────┐   ┌──────────┐  ┌──────────┐  │
         │  │ SRAM ACT │   │ SRAM WGT │  │ SRAM OUT │  │
         │  │ Bank Grp │   │ Bank Grp │  │ Bank Grp │  │
         │  └────┬─────┘   └────┬─────┘  └──────────┘  │
         │       │              │                        │
         │  ┌────▼─────┐  ┌────▼─────┐                  │
         │  │bank_rd_  │  │bank_rd_  │                  │
         │  │mux_act   │  │mux_wgt   │                  │
         │  └────┬─────┘  └────┬─────┘                  │
         │       │              │                        │
         │  ┌────▼─────┐  ┌────▼─────┐                  │
         │  │skew_fifo │  │skew_fifo │  ← Elastic skid  │
         │  │  _act    │  │  _wgt    │    buffer + stall │
         │  └────┬─────┘  └────┬─────┘                  │
         │       └──────┬───────┘                        │
         │         ┌────▼────┐                           │
         │         │   AGU   │  3-stage pipeline         │
         │         │  (WS/OS)│  stall gating             │
         │         └─────────┘                           │
         │  ┌─────────────────┐                          │
         │  │  tile_ctrl_fsm  │  IDLE→COMPUTE→DRAIN      │
         │  └─────────────────┘                          │
         │  ┌─────────────────┐                          │
         │  │  apb_regfile    │  APB slave config regs   │
         │  └─────────────────┘                          │
         └──────────────────────────────────────────────┘
                        │ tile_done / tile_busy
                        ▼
                  Systolic Array
```

---

## 디렉토리 구조

```
├── rtl/                    # 합성 가능한 SystemVerilog (IEEE 1800-2009)
│   ├── agu/                # Address Generation Unit (3-stage pipeline, WS/OS)
│   ├── bank_rd_mux_act/    # Activation bank read MUX
│   ├── bank_rd_mux_wgt/    # Weight bank read MUX
│   ├── top/                # Top-level integration
│   ├── common/             # SRAM wrapper, synchronizer
│   └── filelist_top.f      # 전체 filelist
├── sim/                    # 시뮬레이션 & 테스트벤치
│   ├── top/                # Top-level SV testbench (Verilator)
│   ├── formal/             # SVA formal verification
│   └── cocotb/             # cocotb Tier-3 회귀 테스트
├── syn/                    # 합성 플로우
│   └── constraints/        # SDC (1 GHz 타겟)
├── docs/                   # 설계 문서 (Phase 1~5)
│   ├── phase-1-research/
│   ├── phase-2-architecture/
│   ├── phase-3-uarch/
│   ├── phase-4-rtl/
│   └── phase-5-verify/
└── reviews/                # Phase gate 리뷰 & 판정
    ├── phase-4-rtl/
    ├── phase-5-verify/
    └── phase-6-review/     # 최종 Design Note + Sign-off
```

---

## 빌드 & 시뮬레이션

### 요구 도구

- [Verilator](https://www.veripool.org/verilator/) ≥ 5.0
- [sv2v](https://github.com/zachjs/sv2v) ≥ v0.0.13
- [Icarus Verilog](http://iverilog.icarus.com/) (cocotb용)
- [cocotb](https://www.cocotb.org/) ≥ 1.8
- Python ≥ 3.10

### 시뮬레이션 실행

```bash
# Top-level 통합 시뮬레이션 (Verilator)
make sim TOP=tb_tiling_engine_top

# 차원 파라미터 지정 (Plusarg)
./build/verilator/Vtb_tiling_engine_top +max_m=4 +max_n=4 +max_k=4

# 멀티 시드 스윕 (5 seeds)
for seed in 1234 5678 9999 42 57005; do
  ./build/verilator/Vtb_tiling_engine_top +verilator+seed+$seed | grep -E 'PASS|FAIL'
done

# Lint
make lint
```

---

## 검증 결과 (Phase 5 — PASS)

### SVA Formal Verification

| 모듈 | Properties | 결과 |
|------|-----------|------|
| `skew_fifo_act` | 6 | **ALL PROVEN** (non-vacuous) |
| `skew_fifo_wgt` | 7 | **ALL PROVEN** (non-vacuous) |

### Regression (cocotb Tier-3 + Verilator)

| 테스트 | 범위 | 결과 |
|--------|------|------|
| cocotb T1~T7 | skew_fifo_act/wgt × 5 seeds | **ALL PASS** |
| Top-level multi-seed | 5 seeds, 30% stall | **ALL PASS** |
| Dimension sweep | 2×2×2 / 4×4×4 / 8×8×8 / 16×16×16 | **ALL PASS** |
| 최대 스트레스 | 16×16×16 @ cycle 8237 | **PASS** |

### Phase 6 Sign-off

```
SIGN-OFF: PASS — APPROVED FOR TAPE-OUT
reviews/phase-6-review/sign-off_verdict.txt
```

- Lint: 0 errors
- CDC: single clock domain, 0 crossings
- Synthesizability: confirmed (latch=0, loop=0, error=0)
- 28/28 requirements traced (100%)
- Code quality: avg 8.5/10, 0 HIGH findings

---

## 핵심 설계 결정

### 1. Skew FIFO — Elastic Skid Buffer
Systolic Array의 행(row) i에 데이터를 i 사이클 늦게 공급하기 위한 shift-register delay chain.  
SRAM 1-cycle read latency로 인한 in-flight 데이터 overwrite 방지를 위해 stage-0에 elastic skid buffer 추가.  
→ `o_push_ready[N]` 출력으로 AGU에 backpressure 전달.

### 2. AGU 조합 논리 Stall Gating
`i_fifo_act_push_ready` / `i_fifo_wgt_push_ready` → 조합 논리 `stall` → 3-stage 파이프라인 전체 same-cycle freeze.  
1-cycle slip 없음 (agu.sv:70-71, 277-279).

### 3. WS / OS 모드
Weight Stationary: 루프 순서 N→M→K→batch, 웨이트 l_M==0 && l_N==0 시만 발행.  
Output Stationary: 루프 순서 K→N→M→batch.

---

## 라이선스

MIT License
