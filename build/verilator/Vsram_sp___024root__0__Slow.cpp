// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vsram_sp.h for the primary calling header

#include "Vsram_sp__pch.h"

VL_ATTR_COLD void Vsram_sp___024root___eval_static(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_static\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.__Vtrigprevexpr___TOP__clk__0 = vlSelfRef.clk;
}

VL_ATTR_COLD void Vsram_sp___024root___eval_initial(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_initial\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}

VL_ATTR_COLD void Vsram_sp___024root___eval_final(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_final\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}

VL_ATTR_COLD void Vsram_sp___024root___eval_settle(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___eval_settle\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}

bool Vsram_sp___024root___trigger_anySet__act(const VlUnpacked<QData/*63:0*/, 1> &in);

#ifdef VL_DEBUG
VL_ATTR_COLD void Vsram_sp___024root___dump_triggers__act(const VlUnpacked<QData/*63:0*/, 1> &triggers, const std::string &tag) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___dump_triggers__act\n"); );
    // Body
    if ((1U & (~ (IData)(Vsram_sp___024root___trigger_anySet__act(triggers))))) {
        VL_DBG_MSGS("         No '" + tag + "' region triggers active\n");
    }
    if ((1U & (IData)(triggers[0U]))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 0 is active: @(posedge clk)\n");
    }
}
#endif  // VL_DEBUG

VL_ATTR_COLD void Vsram_sp___024root___ctor_var_reset(Vsram_sp___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vsram_sp___024root___ctor_var_reset\n"); );
    Vsram_sp__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    const uint64_t __VscopeHash = VL_MURMUR64_HASH(vlSelf->vlNamep);
    vlSelf->clk = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 16707436170211756652ull);
    vlSelf->i_ce = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 3451803105808487278ull);
    vlSelf->i_we = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 14374831580376264011ull);
    vlSelf->i_addr = VL_SCOPED_RAND_RESET_I(16, __VscopeHash, 11859596126772393031ull);
    vlSelf->i_wdata = VL_SCOPED_RAND_RESET_I(8, __VscopeHash, 9489723171904495832ull);
    vlSelf->o_rdata = VL_SCOPED_RAND_RESET_I(8, __VscopeHash, 1834409664728480849ull);
    for (int __Vi0 = 0; __Vi0 < 65536; ++__Vi0) {
        vlSelf->sram_sp__DOT__mem[__Vi0] = VL_SCOPED_RAND_RESET_I(8, __VscopeHash, 1012114101778801710ull);
    }
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        vlSelf->__VactTriggered[__Vi0] = 0;
    }
    vlSelf->__Vtrigprevexpr___TOP__clk__0 = 0;
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        vlSelf->__VnbaTriggered[__Vi0] = 0;
    }
}
