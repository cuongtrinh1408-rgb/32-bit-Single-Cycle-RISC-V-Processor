# Run in the project root. Only rtl/control.v is synthesized by synth-control.
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

.PHONY: test-control test-control-unit test-control-path wave-control show-control synth-control prove-control

test-control: test-control-unit test-control-path

test-control-unit: sim/tb_control.vvp
	$(VVP) $<

test-control-path: sim/tb_control_path.vvp
	$(VVP) $< +dump

sim/tb_control.vvp: rtl/control.v formal/control_spec.v tb/tb_control.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_control -o $@ $^

sim/tb_control_path.vvp: rtl/control.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v tb/tb_control_path.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_control_path -o $@ $^

wave-control: test-control-path
	$(GTKWAVE) sim/control_path.vcd tb/control_path.gtkw

show-control: rtl/control.v
	mkdir -p sim
	$(YOSYS) -Q -p 'read_verilog $<; hierarchy -check -top control; proc; opt; check -assert; show -format dot -prefix sim/control control'
	$(DOT) -Tsvg sim/control.dot -o sim/control.svg

synth-control: rtl/control.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/control-synth.log -p 'read_verilog $<; synth -top control; check -assert; stat'

prove-control: rtl/control.v formal/control_spec.v formal/check_control.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/control-proof.log -p 'read_verilog -formal $^; prep -top check_control -flatten; sat -verify -prove-asserts -show instr'
