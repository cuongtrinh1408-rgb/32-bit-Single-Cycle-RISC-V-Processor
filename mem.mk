# Run from the project root. This file only adds targets for lesson 8.
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
YOSYS    ?= yosys
DOT      ?= dot

MEM_RTL := rtl/rv32_core.v rtl/alu.v rtl/control.v rtl/imm_gen.v rtl/pc_reg.v rtl/regfile.v
MODELS  := tb/mem_access.v tb/imem.v tb/dmem.v

.PHONY: test-mem test-mem-unit test-mem-sum test-mem-roundtrip wave-mem show-mem synth-mem prove-mem

test-mem: test-mem-unit test-mem-sum test-mem-roundtrip

test-mem-unit: sim/tb_memory.vvp
	$(VVP) $<

test-mem-sum: sim/tb_rv32_core.vvp tests/sum_1_to_10.hex
	$(VVP) $< +dump

test-mem-roundtrip: sim/tb_rv32_core.vvp tests/mem_roundtrip.hex
	$(VVP) $< +roundtrip +dump

sim/tb_memory.vvp: $(MODELS) tb/tb_memory.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_memory -o $@ $^

sim/tb_rv32_core.vvp: $(MEM_RTL) $(MODELS) tb/rv32_system.v tb/tb_rv32_core.v
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_rv32_core -o $@ $^

wave-mem: test-mem-roundtrip
	$(GTKWAVE) sim/memory.vcd tb/memory.gtkw

# Keep the three instances as blocks to show only the wrapper connections.
show-mem: $(MEM_RTL) $(MODELS) tb/rv32_system.v
	mkdir -p sim
	$(YOSYS) -Q -p 'read_verilog -lib rtl/rv32_core.v tb/imem.v tb/dmem.v; read_verilog tb/rv32_system.v; hierarchy -check -top rv32_system; check -assert; show -format dot -prefix sim/rv32_system rv32_system'
	$(DOT) -Tsvg sim/rv32_system.dot -o sim/rv32_system.svg

# Standalone DMEM inference. Stop before mapping memory to flip-flops.
synth-mem: tb/mem_access.v tb/dmem.v scripts/infer_dmem.ys
	mkdir -p sim
	$(YOSYS) -Q -l sim/mem-synth.log -s scripts/infer_dmem.ys

# The four-state X/Z guard is exercised by Icarus. SAT uses binary inputs.
prove-mem: tb/mem_access.v formal/check_mem_access.v
	mkdir -p sim
	$(YOSYS) -Q -l sim/mem-proof.log -p 'read_verilog -formal -D SYNTHESIS $^; prep -top check_mem_access -flatten; check -assert; sat -verify -prove-asserts -show addr,re,we,index,read_ok,write_ok,fault'
