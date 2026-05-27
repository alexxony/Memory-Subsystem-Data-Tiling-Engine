// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vsram_sp.h for the primary calling header

#include "Vsram_sp__pch.h"

void Vsram_sp___024root___ctor_var_reset(Vsram_sp___024root* vlSelf);

Vsram_sp___024root::Vsram_sp___024root(Vsram_sp__Syms* symsp, const char* namep)
 {
    vlSymsp = symsp;
    vlNamep = strdup(namep);
    // Reset structure values
    Vsram_sp___024root___ctor_var_reset(this);
}

void Vsram_sp___024root::__Vconfigure(bool first) {
    (void)first;  // Prevent unused variable warning
}

Vsram_sp___024root::~Vsram_sp___024root() {
    VL_DO_DANGLING(std::free(const_cast<char*>(vlNamep)), vlNamep);
}
