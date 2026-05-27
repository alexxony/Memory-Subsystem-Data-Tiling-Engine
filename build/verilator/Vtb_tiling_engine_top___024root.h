// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vtb_tiling_engine_top.h for the primary calling header

#ifndef VERILATED_VTB_TILING_ENGINE_TOP___024ROOT_H_
#define VERILATED_VTB_TILING_ENGINE_TOP___024ROOT_H_  // guard

#include "verilated.h"
#include "verilated_timing.h"


class Vtb_tiling_engine_top__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vtb_tiling_engine_top___024root final {
  public:

    // DESIGN SPECIFIC STATE
    // Anonymous structures to workaround compiler member-count bugs
    struct {
        CData/*0:0*/ tb_tiling_engine_top__DOT__clk;
        CData/*0:0*/ tb_tiling_engine_top__DOT__rst_n;
        CData/*0:0*/ tb_tiling_engine_top__DOT__psel;
        CData/*0:0*/ tb_tiling_engine_top__DOT__penable;
        CData/*0:0*/ tb_tiling_engine_top__DOT__pwrite;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__fill_arrived_q;
        CData/*1:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__apb_state_q;
        CData/*1:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__apb_state_d;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__ctrl_enable_q;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__tile_start_pulse;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__wr_en;
        CData/*2:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__state_q;
        CData/*2:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__state_d;
        CData/*5:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__drain_counter_q;
        CData/*5:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__drain_counter_d;
        CData/*2:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__abort_timer_q;
        CData/*2:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__abort_timer_d;
        CData/*1:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__mode_latched_q;
        CData/*1:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_tile_ctrl_fsm__DOT__mode_latched_d;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__agu_active_q;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__stall;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__last_addr_pulse_q;
        CData/*1:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__mode_q;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__last_now;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__s1_active_q;
        CData/*0:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__s1_wgt_gate_q;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__79__03a75__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__74__03a70__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__69__03a65__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__64__03a60__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__59__03a55__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__54__03a50__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__49__03a45__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__44__03a40__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__39__03a35__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__34__03a30__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__29__03a25__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__24__03a20__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__19__03a15__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__14__03a10__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__occupancy_q__BRA__9__03a5__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__79__03a75__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__74__03a70__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__69__03a65__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__64__03a60__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__59__03a55__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__54__03a50__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__49__03a45__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__44__03a40__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__39__03a35__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__34__03a30__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__29__03a25__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__24__03a20__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__19__03a15__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__14__03a10__KET__;
        CData/*4:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__occupancy_q__BRA__9__03a5__KET__;
        CData/*0:0*/ __VstlFirstIteration;
        CData/*0:0*/ __VstlPhaseResult;
        CData/*0:0*/ __Vtrigprevexpr___TOP__tb_tiling_engine_top__DOT__clk__0;
        CData/*0:0*/ __Vtrigprevexpr___TOP__tb_tiling_engine_top__DOT__rst_n__0;
        CData/*0:0*/ __VactPhaseResult;
        CData/*0:0*/ __VinactPhaseResult;
        CData/*0:0*/ __VnbaPhaseResult;
        SData/*11:0*/ tb_tiling_engine_top__DOT__paddr;
    };
    struct {
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__act_ce_d1;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__wgt_ce_d1;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_M_q;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_N_q;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_K_q;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_batch_q;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_M_d;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_N_d;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_K_d;
        SData/*11:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__l_batch_d;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__act_valid_q;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_agu__DOT__wgt_valid_q;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_bank_rd_mux_act__DOT__valid_q;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_bank_rd_mux_wgt__DOT__valid_q;
        VlWide<8>/*255:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__chain_vld_q;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__push_en;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_act__DOT__pop_en;
        VlWide<8>/*255:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__chain_vld_q;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__push_en;
        SData/*15:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_skew_fifo_wgt__DOT__pop_en;
        IData/*31:0*/ tb_tiling_engine_top__DOT__pwdata;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__shadow_mode_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__main_mode_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__shadow_tile_m_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__main_tile_m_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__shadow_tile_n_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__main_tile_n_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__shadow_tile_k_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__main_tile_k_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__shadow_tile_b_q;
        IData/*31:0*/ tb_tiling_engine_top__DOT__u_dut__DOT__u_apb_regfile__DOT__main_tile_b_q;
        IData/*31:0*/ __VactIterCount;
        IData/*31:0*/ __VinactIterCount;
        IData/*31:0*/ __Vi;
        VlUnpacked<QData/*63:0*/, 1> __VstlTriggered;
        VlUnpacked<QData/*63:0*/, 1> __VactTriggered;
        VlUnpacked<QData/*63:0*/, 1> __VactTriggeredAcc;
        VlUnpacked<QData/*63:0*/, 1> __VnbaTriggered;
    };
    VlDelayScheduler __VdlySched;
    VlTriggerScheduler __VtrigSched_h09e45e50__0;

    // INTERNAL VARIABLES
    Vtb_tiling_engine_top__Syms* vlSymsp;
    const char* vlNamep;

    // CONSTRUCTORS
    Vtb_tiling_engine_top___024root(Vtb_tiling_engine_top__Syms* symsp, const char* namep);
    ~Vtb_tiling_engine_top___024root();
    VL_UNCOPYABLE(Vtb_tiling_engine_top___024root);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
