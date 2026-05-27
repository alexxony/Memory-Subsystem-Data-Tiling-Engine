# refc/Makefile — build the C reference model and run the bandwidth probe.
#
# Targets:
#   make           — compile refc binary
#   make run       — run, write docs/phase-2-architecture/bandwidth_report.json
#   make clean

CC      ?= gcc
CFLAGS  ?= -O2 -std=c11 -Wall -Wextra -Werror -Wno-unused-parameter
SRCS     = tiling_engine_ref.c main.c
OBJS     = $(SRCS:.c=.o)
TARGET   = refc_runner

PROJ_ROOT ?= ..
OUT_PATH  ?= $(PROJ_ROOT)/docs/phase-2-architecture/bandwidth_report.json

all: $(TARGET)

$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^

%.o: %.c tiling_engine_ref.h
	$(CC) $(CFLAGS) -c -o $@ $<

run: $(TARGET)
	./$(TARGET) $(OUT_PATH)

clean:
	rm -f $(OBJS) $(TARGET)

.PHONY: all run clean
