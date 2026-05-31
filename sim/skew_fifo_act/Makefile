TOPLEVEL_LANG = verilog
SIM           ?= icarus
TOPLEVEL      = skew_fifo_act
MODULE        = test_skew_fifo_act

VERILOG_SOURCES = ../../rtl/skew_fifo_act/skew_fifo_act.sv

ifeq ($(SIM),icarus)
  COMPILE_ARGS += -g2012 -DNO_SYNTH
endif

export COCOTB_RESOLVE_X ?= RANDOM

include $(shell cocotb-config --makefiles)/Makefile.sim
