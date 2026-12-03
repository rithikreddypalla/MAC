# Simulate the pipelined MAC unit with Icarus Verilog

SRC := mac.v register.v adder.v sla.v

.PHONY: all test exhaustive wave clean

all: test

build:
	mkdir -p build

# Directed test with edge cases, reads inputs.txt, takes about a second
test: build
	iverilog -g2012 -o build/mac_sim $(SRC) mac_tb.v
	vvp build/mac_sim | tee build/log
	@grep -q 'ALL TESTS PASSED' build/log

# Every signed 8-bit operand pair, 65536 products streamed back to back
# Takes about two minutes
exhaustive: build
	iverilog -g2012 -o build/mac_exhaustive $(SRC) mac_exhaustive_tb.v
	vvp build/mac_exhaustive | tee build/log_exhaustive
	@grep -q 'ALL TESTS PASSED' build/log_exhaustive

wave: test
	gtkwave build/mac.vcd

clean:
	rm -rf build
