# Run from the root of the project. Only sim/ receives generated files.
PYTHON   ?= python3
IVERILOG ?= iverilog
VVP      ?= vvp
GTKWAVE  ?= gtkwave
SEED     ?= 2027
export VVP IVERILOG SEED

CPU9 := rtl/rv32_core.v rtl/alu.v rtl/pc_reg.v rtl/control.v rtl/regfile.v rtl/imm_gen.v
SYS9 := tb/rv32_system.v tb/imem.v tb/dmem.v tb/mem_access.v tb/tb_verify.v
SIM9 := sim/tb_verify.vvp

.PHONY: test-verify wave-verify check-bug check-all

test-verify: $(SIM9)
	$(PYTHON) -B scripts/verify_cpu.py

$(SIM9): $(CPU9) $(SYS9) verify.mk
	mkdir -p sim
	$(IVERILOG) -g2012 -Wall -s tb_verify -o $@ $(CPU9) $(SYS9)

wave-verify: test-verify
	$(GTKWAVE) sim/verify.vcd tb/verify.gtkw

check-bug: test-verify
	$(PYTHON) -B scripts/verify_cpu.py --mutate $(CPU9) $(SYS9)

check-all: check-bug
	$(PYTHON) -B scripts/regress.py
