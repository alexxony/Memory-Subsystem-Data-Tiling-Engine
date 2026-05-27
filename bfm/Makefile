# BFM build (pure C timing model)
CC      = gcc
CFLAGS  = -std=c11 -Wall -Wextra -O2 -fPIC -Iinclude -I../refc
LDFLAGS =

SRC     = src/tiling_engine_bfm.c src/bfm_test_main.c
REFSRC  = ../refc/tiling_engine_ref.c
OUT     = build/bfm_test

.PHONY: all build run clean

all: build

build: $(OUT)

$(OUT): $(SRC) $(REFSRC)
	@mkdir -p build logs
	$(CC) $(CFLAGS) $(SRC) $(REFSRC) -o $(OUT) $(LDFLAGS)

run: build
	@mkdir -p logs
	./$(OUT) logs

clean:
	rm -rf build logs
