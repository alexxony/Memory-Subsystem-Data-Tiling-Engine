TOPLEVEL_LANG = verilog
SIM           ?= icarus
TOPLEVEL      = skew_fifo_wgt
MODULE        = test_skew_fifo_wgt

VERILOG_SOURCES = ../../rtl/skew_fifo_wgt/skew_fifo_wgt.sv

ifeq ($(SIM),icarus)
  COMPILE_ARGS += -g2012 -DNO_SYNTH
endif

export COCOTB_RESOLVE_X ?= RANDOM

include $(shell cocotb-config --makefiles)/Makefile.sim
