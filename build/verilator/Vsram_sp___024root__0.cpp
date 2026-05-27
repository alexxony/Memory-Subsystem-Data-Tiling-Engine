// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vsram_sp.h for the primary calling header

#include "Vsram_sp__pch.h"

void Vsram_sp___024root___eval_triggers_vec__act(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_triggers_vec__act\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.__VactTriggered[0U] = (QData)((IData)(
                                                    ((IData)(vlSelfRef.clk) 
                                                     & (~ (IData)(vlSelfRef.__Vtrigprevexpr___TOP__clk__0)))));
    vlSelfRef.__Vtrigprevexpr___TOP__clk__0 = vlSelfRef.clk;
}

bool Vsram_sp___024root___trigger_anySet__act(const VlUnpacked<QData/*63:0*/, 1> &in) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___trigger_anySet__act\n"); );
    // Locals
    IData/*31:0*/ n;
    // Body
    n = 0U;
    do {
        if (in[n]) {
            return (1U);
        }
        n = ((IData)(1U) + n);
    } while ((1U > n));
    return (0U);
}

void Vsram_sp___024root___nba_sequent__TOP__0(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___nba_sequent__TOP__0\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*7:0*/ __VdlyVal__sram_sp__DOT__mem__v0;
    __VdlyVal__sram_sp__DOT__mem__v0 = 0;
    SData/*15:0*/ __VdlyDim0__sram_sp__DOT__mem__v0;
    __VdlyDim0__sram_sp__DOT__mem__v0 = 0;
    CData/*0:0*/ __VdlySet__sram_sp__DOT__mem__v0;
    __VdlySet__sram_sp__DOT__mem__v0 = 0;
    // Body
    __VdlySet__sram_sp__DOT__mem__v0 = 0U;
    if (vlSelfRef.i_ce) {
        if (vlSelfRef.i_we) {
            __VdlyVal__sram_sp__DOT__mem__v0 = vlSelfRef.i_wdata;
            __VdlyDim0__sram_sp__DOT__mem__v0 = vlSelfRef.i_addr;
            __VdlySet__sram_sp__DOT__mem__v0 = 1U;
            vlSelfRef.o_rdata = 0U;
        } else {
            vlSelfRef.o_rdata = vlSelfRef.sram_sp__DOT__mem
                [vlSelfRef.i_addr];
        }
    }
    if (__VdlySet__sram_sp__DOT__mem__v0) {
        vlSelfRef.sram_sp__DOT__mem[__VdlyDim0__sram_sp__DOT__mem__v0] 
            = __VdlyVal__sram_sp__DOT__mem__v0;
    }
}

void Vsram_sp___024root___eval_nba(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_nba\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*7:0*/ __Vinline__nba_sequent__TOP__0___VdlyVal__sram_sp__DOT__mem__v0;
    __Vinline__nba_sequent__TOP__0___VdlyVal__sram_sp__DOT__mem__v0 = 0;
    SData/*15:0*/ __Vinline__nba_sequent__TOP__0___VdlyDim0__sram_sp__DOT__mem__v0;
    __Vinline__nba_sequent__TOP__0___VdlyDim0__sram_sp__DOT__mem__v0 = 0;
    CData/*0:0*/ __Vinline__nba_sequent__TOP__0___VdlySet__sram_sp__DOT__mem__v0;
    __Vinline__nba_sequent__TOP__0___VdlySet__sram_sp__DOT__mem__v0 = 0;
    // Body
    if ((1ULL & vlSelfRef.__VnbaTriggered[0U])) {
        __Vinline__nba_sequent__TOP__0___VdlySet__sram_sp__DOT__mem__v0 = 0U;
        if (vlSelfRef.i_ce) {
            if (vlSelfRef.i_we) {
                __Vinline__nba_sequent__TOP__0___VdlyVal__sram_sp__DOT__mem__v0 
                    = vlSelfRef.i_wdata;
                __Vinline__nba_sequent__TOP__0___VdlyDim0__sram_sp__DOT__mem__v0 
                    = vlSelfRef.i_addr;
                __Vinline__nba_sequent__TOP__0___VdlySet__sram_sp__DOT__mem__v0 = 1U;
                vlSelfRef.o_rdata = 0U;
            } else {
                vlSelfRef.o_rdata = vlSelfRef.sram_sp__DOT__mem
                    [vlSelfRef.i_addr];
            }
        }
        if (__Vinline__nba_sequent__TOP__0___VdlySet__sram_sp__DOT__mem__v0) {
            vlSelfRef.sram_sp__DOT__mem[__Vinline__nba_sequent__TOP__0___VdlyDim0__sram_sp__DOT__mem__v0] 
                = __Vinline__nba_sequent__TOP__0___VdlyVal__sram_sp__DOT__mem__v0;
        }
    }
}

void Vsram_sp___024root___trigger_orInto__act_vec_vec(VlUnpacked<QData/*63:0*/, 1> &out, const VlUnpacked<QData/*63:0*/, 1> &in) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___trigger_orInto__act_vec_vec\n"); );
    // Locals
    IData/*31:0*/ n;
    // Body
    n = 0U;
    do {
        out[n] = (out[n] | in[n]);
        n = ((IData)(1U) + n);
    } while ((0U >= n));
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vsram_sp___024root___dump_triggers__act(const VlUnpacked<QData/*63:0*/, 1> &triggers, const std::string &tag);
#endif  // VL_DEBUG

bool Vsram_sp___024root___eval_phase__act(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_phase__act\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vsram_sp___024root___eval_triggers_vec__act(vlSelf);
#ifdef VL_DEBUG
    if (VL_UNLIKELY(vlSymsp->_vm_contextp__->debug())) {
        Vsram_sp___024root___dump_triggers__act(vlSelfRef.__VactTriggered, "act"s);
    }
#endif
    Vsram_sp___024root___trigger_orInto__act_vec_vec(vlSelfRef.__VnbaTriggered, vlSelfRef.__VactTriggered);
    return (0U);
}

void Vsram_sp___024root___trigger_clear__act(VlUnpacked<QData/*63:0*/, 1> &out) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___trigger_clear__act\n"); );
    // Locals
    IData/*31:0*/ n;
    // Body
    n = 0U;
    do {
        out[n] = 0ULL;
        n = ((IData)(1U) + n);
    } while ((1U > n));
}

bool Vsram_sp___024root___eval_phase__nba(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_phase__nba\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*0:0*/ __VnbaExecute;
    // Body
    __VnbaExecute = Vsram_sp___024root___trigger_anySet__act(vlSelfRef.__VnbaTriggered);
    if (__VnbaExecute) {
        Vsram_sp___024root___eval_nba(vlSelf);
        Vsram_sp___024root___trigger_clear__act(vlSelfRef.__VnbaTriggered);
    }
    return (__VnbaExecute);
}

void Vsram_sp___024root___eval(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    IData/*31:0*/ __VnbaIterCount;
    // Body
    __VnbaIterCount = 0U;
    do {
        if (VL_UNLIKELY(((0x00002710U < __VnbaIterCount)))) {
#ifdef VL_DEBUG
            Vsram_sp___024root___dump_triggers__act(vlSelfRef.__VnbaTriggered, "nba"s);
#endif
            VL_FATAL_MT("rtl/common/sram_sp.sv", 5, "", "DIDNOTCONVERGE: NBA region did not converge after '--converge-limit' of 10000 tries");
        }
        __VnbaIterCount = ((IData)(1U) + __VnbaIterCount);
        vlSelfRef.__VactIterCount = 0U;
        do {
            if (VL_UNLIKELY(((0x00002710U < vlSelfRef.__VactIterCount)))) {
#ifdef VL_DEBUG
                Vsram_sp___024root___dump_triggers__act(vlSelfRef.__VactTriggered, "act"s);
#endif
                VL_FATAL_MT("rtl/common/sram_sp.sv", 5, "", "DIDNOTCONVERGE: Active region did not converge after '--converge-limit' of 10000 tries");
            }
            vlSelfRef.__VactIterCount = ((IData)(1U) 
                                         + vlSelfRef.__VactIterCount);
            vlSelfRef.__VactPhaseResult = Vsram_sp___024root___eval_phase__act(vlSelf);
        } while (vlSelfRef.__VactPhaseResult);
        vlSelfRef.__VnbaPhaseResult = Vsram_sp___024root___eval_phase__nba(vlSelf);
    } while (vlSelfRef.__VnbaPhaseResult);
}

#ifdef VL_DEBUG
void Vsram_sp___024root___eval_debug_assertions(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_debug_assertions\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if (VL_UNLIKELY(((vlSelfRef.clk & 0xfeU)))) {
        Verilated::overWidthError("clk");
    }
    if (VL_UNLIKELY(((vlSelfRef.i_ce & 0xfeU)))) {
        Verilated::overWidthError("i_ce");
    }
    if (VL_UNLIKELY(((vlSelfRef.i_we & 0xfeU)))) {
        Verilated::overWidthError("i_we");
    }
}
#endif  // VL_DEBUG
