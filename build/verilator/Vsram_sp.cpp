// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Model implementation (design independent parts)

#include "Vsram_sp__pch.h"

//============================================================
// Constructors

Vsram_sp::Vsram_sp(VerilatedContext* _vcontextp__, const char* _vcname__)
    : VerilatedModel{*_vcontextp__}
    , vlSymsp{new Vsram_sp__Syms(contextp(), _vcname__, this)}
    , clk{vlSymsp->TOP.clk}
    , i_ce{vlSymsp->TOP.i_ce}
    , i_we{vlSymsp->TOP.i_we}
    , i_wdata{vlSymsp->TOP.i_wdata}
    , o_rdata{vlSymsp->TOP.o_rdata}
    , i_addr{vlSymsp->TOP.i_addr}
    , rootp{&(vlSymsp->TOP)}
{
    // Register model with the context
    contextp()->addModel(this);
}

Vsram_sp::Vsram_sp(const char* _vcname__)
    : Vsram_sp(Verilated::threadContextp(), _vcname__)
{
}

//============================================================
// Destructor

Vsram_sp::~Vsram_sp() {
    delete vlSymsp;
}

//============================================================
// Evaluation function

#ifdef VL_DEBUG
void Vsram_sp___024root___eval_debug_assertions(Vsram_sp___024root* vlSelf);
#endif  // VL_DEBUG
void Vsram_sp___024root___eval_static(Vsram_sp___024root* vlSelf);
void Vsram_sp___024root___eval_initial(Vsram_sp___024root* vlSelf);
void Vsram_sp___024root___eval_settle(Vsram_sp___024root* vlSelf);
void Vsram_sp___024root___eval(Vsram_sp___024root* vlSelf);

void Vsram_sp::eval_step() {
    VL_DEBUG_IF(VL_DBG_MSGF("+++++TOP Evaluate Vsram_sp::eval_step\n"); );
#ifdef VL_DEBUG
    // Debug assertions
    Vsram_sp___024root___eval_debug_assertions(&(vlSymsp->TOP));
#endif  // VL_DEBUG
    vlSymsp->__Vm_deleter.deleteAll();
    if (VL_UNLIKELY(!vlSymsp->__Vm_didInit)) {
        VL_DEBUG_IF(VL_DBG_MSGF("+ Initial\n"););
        Vsram_sp___024root___eval_static(&(vlSymsp->TOP));
        Vsram_sp___024root___eval_initial(&(vlSymsp->TOP));
        Vsram_sp___024root___eval_settle(&(vlSymsp->TOP));
        vlSymsp->__Vm_didInit = true;
    }
    VL_DEBUG_IF(VL_DBG_MSGF("+ Eval\n"););
    Vsram_sp___024root___eval(&(vlSymsp->TOP));
    // Evaluate cleanup
    Verilated::endOfEval(vlSymsp->__Vm_evalMsgQp);
}

//============================================================
// Events and timing
bool Vsram_sp::eventsPending() { return false; }

uint64_t Vsram_sp::nextTimeSlot() {
    VL_FATAL_MT(__FILE__, __LINE__, "", "No delays in the design");
    return 0;
}

//============================================================
// Utilities

const char* Vsram_sp::name() const {
    return vlSymsp->name();
}

//============================================================
// Invoke final blocks

void Vsram_sp___024root___eval_final(Vsram_sp___024root* vlSelf);

VL_ATTR_COLD void Vsram_sp::final() {
    contextp()->executingFinal(true);
    Vsram_sp___024root___eval_final(&(vlSymsp->TOP));
    contextp()->executingFinal(false);
}

//============================================================
// Implementations of abstract methods from VerilatedModel

const char* Vsram_sp::hierName() const { return vlSymsp->name(); }
const char* Vsram_sp::modelName() const { return "Vsram_sp"; }
unsigned Vsram_sp::threads() const { return 1; }
void Vsram_sp::prepareClone() const { contextp()->prepareClone(); }
void Vsram_sp::atClone() const {
    contextp()->threadPoolpOnClone();
}
