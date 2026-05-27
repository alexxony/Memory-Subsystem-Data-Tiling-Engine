// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Symbol table internal header
//
// Internal details; most calling programs do not need this header,
// unless using verilator public meta comments.

#ifndef VERILATED_VSRAM_SP__SYMS_H_
#define VERILATED_VSRAM_SP__SYMS_H_  // guard

#include "verilated.h"

// INCLUDE MODEL CLASS

#include "Vsram_sp.h"

// INCLUDE MODULE CLASSES
#include "Vsram_sp___024root.h"

// SYMS CLASS (contains all model state)
class alignas(VL_CACHE_LINE_BYTES) Vsram_sp__Syms final : public VerilatedSyms {
  public:
    // INTERNAL STATE
    Vsram_sp* const __Vm_modelp;
    VlDeleter __Vm_deleter;
    bool __Vm_didInit = false;

    // MODULE INSTANCE STATE
    Vsram_sp___024root             TOP;

    // CONSTRUCTORS
    Vsram_sp__Syms(VerilatedContext* contextp, const char* namep, Vsram_sp* modelp);
    ~Vsram_sp__Syms();

    // METHODS
    const char* name() const { return TOP.vlNamep; }
};

#endif  // guard
