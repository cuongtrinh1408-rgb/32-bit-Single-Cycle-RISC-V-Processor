# Run from the project root. The existing ALU Makefile stays unchanged.
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

.PHONY: test-regfile test-rf-only test-rf-alu wave-regfile show-regfile synth-regfile

test-regfile: test-rf-only test-rf-alu

test-rf-only: sim/tb_regfile.vvp
	$(VVP) $< +dump

test-rf-alu: sim/tb_regfile_alu.vvp
	$(VVP) $< +dump

sim/tb_regfile.vvp: rtl/regfile.v tb/tb_regfile.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_regfile -o $@ $^

sim/tb_regfile_alu.vvp: rtl/regfile.v rtl/alu.v tb/tb_regfile_alu.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_regfile_alu -o $@ $^

wave-regfile: test-rf-alu
	$(GTKWAVE) sim/regfile_alu.vcd tb/regfile_alu.gtkw

show-regfile: rtl/regfile.v
	mkdir -p sim
	$(YOSYS) -Q -p 'read_verilog $<; hierarchy -check -top regfile; proc; opt; memory_collect; check -assert; show -format dot -prefix sim/regfile regfile'
	$(DOT) -Tsvg sim/regfile.dot -o sim/regfile.svg

synth-regfile: rtl/regfile.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/regfile-synth.log -p 'read_verilog $<; synth -top regfile; check -assert; stat'
