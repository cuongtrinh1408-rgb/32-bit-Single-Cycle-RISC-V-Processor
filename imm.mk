# Run from the root of riscv-single-cycle. Lessons 2 and 3 stay unchanged.
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

.PHONY: test-imm test-imm-unit test-imm-path wave-imm show-imm synth-imm

test-imm: test-imm-unit test-imm-path

test-imm-unit: sim/tb_imm_gen.vvp
	$(VVP) $<

test-imm-path: sim/tb_imm_path.vvp
	$(VVP) $< +dump

sim/tb_imm_gen.vvp: rtl/imm_gen.v tb/tb_imm_gen.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_imm_gen -o $@ $^

sim/tb_imm_path.vvp: rtl/imm_gen.v rtl/regfile.v rtl/alu.v tb/tb_imm_path.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_imm_path -o $@ $^

wave-imm: test-imm-path
	$(GTKWAVE) sim/imm_path.vcd tb/imm_path.gtkw

show-imm: rtl/imm_gen.v
	mkdir -p sim
	$(YOSYS) -Q -p 'read_verilog $<; hierarchy -check -top imm_gen; proc; opt; check -assert; show -format dot -prefix sim/imm_gen imm_gen'
	$(DOT) -Tsvg sim/imm_gen.dot -o sim/imm_gen.svg

synth-imm: rtl/imm_gen.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/imm-synth.log -p 'read_verilog $<; synth -top imm_gen; check -assert; stat'

.PHONY: prove-imm
prove-imm: rtl/imm_gen.v formal/check_imm.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/imm-proof.log -p 'read_verilog -formal $^; prep -top check_imm -flatten; sat -verify -prove-asserts'
