// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_tiling_engine_top.h for the primary calling header

#include "Vtb_tiling_engine_top__pch.h"

void Vtb_tiling_engine_top___024root___ctor_var_reset(Vtb_tiling_engine_top___024root* vlSelf);

Vtb_tiling_engine_top___024root::Vtb_tiling_engine_top___024root(Vtb_tiling_engine_top__Syms* symsp, const char* namep)
    : __VdlySched{*symsp->_vm_contextp__}
 {
    vlSymsp = symsp;
    vlNamep = strdup(namep);
    // Reset structure values
    Vtb_tiling_engine_top___024root___ctor_var_reset(this);
}

void Vtb_tiling_engine_top___024root::__Vconfigure(bool first) {
    (void)first;  // Prevent unused variable warning
}

Vtb_tiling_engine_top___024root::~Vtb_tiling_engine_top___024root() {
    VL_DO_DANGLING(std::free(const_cast<char*>(vlNamep)), vlNamep);
}
