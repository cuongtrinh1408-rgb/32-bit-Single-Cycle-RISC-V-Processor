# Run from the project root. The core reuses the RTL from lessons 2 through 6.
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

CORE_RTL := rtl/rv32_core.v rtl/pc_reg.v rtl/control.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v

.PHONY: test-core test-core-ops test-core-sum wave-core show-core synth-core prove-core

test-core: test-core-ops test-core-sum

test-core-ops: sim/tb_core_ops.vvp
	$(VVP) $<

test-core-sum: sim/tb_core_sum.vvp
	$(VVP) $< +dump

sim/tb_core_ops.vvp: $(CORE_RTL) tb/tb_core_ops.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_core_ops -o $@ $^

sim/tb_core_sum.vvp: $(CORE_RTL) tb/tb_core_sum.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_core_sum -o $@ $^

wave-core: test-core-sum
	$(GTKWAVE) sim/core_sum.vcd tb/core_sum.gtkw

show-core: $(CORE_RTL)
	mkdir -p sim
	$(YOSYS) -Q -p 'read_verilog $^; hierarchy -check -top rv32_core; proc; opt; check -assert; show -format dot -prefix sim/rv32_core rv32_core; show -format dot -prefix sim/core_wb rv32_core/w:wb_data %ci2'
	$(DOT) -Tsvg sim/rv32_core.dot -o sim/rv32_core.svg
	$(DOT) -Tsvg sim/core_wb.dot -o sim/core_wb.svg

synth-core: $(CORE_RTL)
	mkdir -p sim
	$(YOSYS) -Q -l sim/core-synth.log -p 'read_verilog $^; synth -top rv32_core; check -assert; stat'

prove-core: $(CORE_RTL) formal/control_spec.v formal/check_core.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/core-proof.log -p 'read_verilog -formal $^; prep -top check_core -flatten; check -assert; memory_map; opt -full; check -assert; sat -seq 2 -verify -prove-asserts -show instr,rst,pc,dmem_re,dmem_we,illegal'
