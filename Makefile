# Project entry points. Keep the individual test and synthesis targets available.
.DEFAULT_GOAL := test
.PHONY: test check wave

test:
	$(MAKE) --no-print-directory -f verify.mk test-verify

check:
	$(MAKE) --no-print-directory -f verify.mk check-all

wave:
	$(MAKE) --no-print-directory -f verify.mk wave-verify

IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

.PHONY: test-alu wave-alu show-alu synth-alu

test-alu: sim/tb_alu.vvp
	$(VVP) $< +dump

sim/tb_alu.vvp: rtl/alu.v tb/tb_alu.v | sim
	$(IVERILOG) -g2012 -Wall -s tb_alu -o $@ $^

sim:
	mkdir -p $@

wave-alu: test-alu
	$(GTKWAVE) sim/alu.vcd

show-alu: rtl/alu.v | sim
	$(YOSYS) -Q -p 'read_verilog $<; hierarchy -check -top alu; proc; opt; check -assert; show -format dot -prefix sim/alu alu'
	$(DOT) -Tsvg sim/alu.dot -o sim/alu.svg

synth-alu: rtl/alu.v | sim
	$(YOSYS) -Q -l sim/alu-synth.log -p 'read_verilog $<; synth -top alu; check -assert; stat'
