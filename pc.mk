# Run from the project root with the RTL from lessons 2 through 5.
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

.PHONY: test-pc test-pc-unit test-pc-path wave-pc show-pc synth-pc prove-pc

test-pc: test-pc-unit test-pc-path

test-pc-unit: sim/tb_pc_reg.vvp
	$(VVP) $< +dump

test-pc-path: sim/tb_pc_path.vvp
	$(VVP) $< +dump

sim/tb_pc_reg.vvp: rtl/pc_reg.v tb/tb_pc_reg.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_pc_reg -o $@ $^

sim/tb_pc_path.vvp: rtl/pc_reg.v rtl/control.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v tb/tb_pc_path.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_pc_path -o $@ $^

wave-pc: test-pc-path
	$(GTKWAVE) sim/pc_path.vcd tb/pc_path.gtkw

show-pc: rtl/pc_reg.v
	mkdir -p sim
	$(YOSYS) -Q -p 'read_verilog $<; hierarchy -check -top pc_reg; proc; opt; check -assert; show -format dot -prefix sim/pc_reg pc_reg'
	$(DOT) -Tsvg sim/pc_reg.dot -o sim/pc_reg.svg

synth-pc: rtl/pc_reg.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/pc-synth.log -p 'read_verilog $<; synth -top pc_reg; check -assert; stat'

prove-pc: rtl/pc_reg.v formal/check_pc.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/pc-proof.log -p 'read_verilog -formal $^; prep -top check_pc -flatten; sat -seq 2 -tempinduct -maxsteps 8 -verify -prove-asserts'
