// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vsram_sp.h for the primary calling header

#ifndef VERILATED_VSRAM_SP___024ROOT_H_
#define VERILATED_VSRAM_SP___024ROOT_H_  // guard

#include "verilated.h"


class Vsram_sp__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vsram_sp___024root final {
  public:

    // DESIGN SPECIFIC STATE
    VL_IN8(clk,0,0);
    VL_IN8(i_ce,0,0);
    VL_IN8(i_we,0,0);
    VL_IN8(i_wdata,7,0);
    VL_OUT8(o_rdata,7,0);
    CData/*0:0*/ __Vtrigprevexpr___TOP__clk__0;
    CData/*0:0*/ __VactPhaseResult;
    CData/*0:0*/ __VnbaPhaseResult;
    VL_IN16(i_addr,15,0);
    IData/*31:0*/ __VactIterCount;
    VlUnpacked<CData/*7:0*/, 65536> sram_sp__DOT__mem;
    VlUnpacked<QData/*63:0*/, 1> __VactTriggered;
    VlUnpacked<QData/*63:0*/, 1> __VnbaTriggered;

    // INTERNAL VARIABLES
    Vsram_sp__Syms* vlSymsp;
    const char* vlNamep;

    // CONSTRUCTORS
    Vsram_sp___024root(Vsram_sp__Syms* symsp, const char* namep);
    ~Vsram_sp___024root();
    VL_UNCOPYABLE(Vsram_sp___024root);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
