# Design and Verification of a 32-bit Single-Cycle RISC-V Processor

## Scope

The core implements a 15-instruction subset of RV32I. A program counter, a 32 × 32-bit
register file, a ten-operation ALU, an immediate generator and a decoder form the core.
Instruction and data memories have separate ports. The design assumes combinational
memory reads with no stalls. Pipeline stages, caches, traps, interrupts and the other
RV32I instructions are outside this design.

Run `make check` from the repository root to reproduce the
[simulation, formal and synthesis results](results.md).

![Datapath with separate instruction and data memories and a register write-back path](datapath.svg)

At a given PC, the instruction memory supplies the current instruction. Register reads,
decode, the ALU, the load path and the next-PC logic settle within one clock period.
The rising edge commits the next PC and any permitted register or memory write.
All addresses are byte addresses. All arithmetic results and PC updates wrap to 32 bits.

## File and port contract

The module name matches the file stem. Unmarked ports are one bit wide. Only
`rtl/` is part of the Yosys synthesis target `rv32_core`.

| File | Inputs | Outputs | Role |
| --- | --- | --- | --- |
| `rtl/rv32_core.v` | `clk`, `rst`, `instr[31:0]`, `dmem_rdata[31:0]` | `pc[31:0]`, `dmem_addr[31:0]`, `dmem_wdata[31:0]`, `dmem_re`, `dmem_we`, `illegal` | Connect the datapath and control. Select next PC and register write-back. |
| `rtl/pc_reg.v` | `clk`, `rst`, `pc_next[31:0]` | `pc[31:0]` | Latch next PC on the rising edge. Synchronous active-high reset selects zero. |
| `rtl/regfile.v` | `clk`, `we`, `rs1[4:0]`, `rs2[4:0]`, `rd[4:0]`, `wdata[31:0]` | `rdata1[31:0]`, `rdata2[31:0]` | Two combinational reads and one rising-edge write. Ignore writes to x0. |
| `rtl/imm_gen.v` | `instr[31:0]`, `imm_sel[1:0]` | `imm[31:0]` | Generate a sign-extended immediate, or zero for NONE. |
| `rtl/control.v` | `instr[31:0]` | `alu_op[3:0]`, `imm_sel[1:0]`, `branch[1:0]`, `alu_src_imm`, `reg_write`, `mem_read`, `mem_write`, `illegal` | Decode the instruction. Reject all encodings outside the subset. |
| `rtl/alu.v` | `a[31:0]`, `b[31:0]`, `alu_op[3:0]` | `result[31:0]`, `zero` | Compute one of ten operations. Assert zero when the 32-bit result is zero. |
| `tb/imem.v` | `addr[31:0]` | `instr[31:0]`, `fault` | Asynchronous instruction ROM. Connect addr to pc. |
| `tb/dmem.v` | `clk`, `re`, `we`, `addr[31:0]`, `wdata[31:0]` | `rdata[31:0]`, `fault` | Combinational read when re is high. Rising-edge write when we is high. |

The [system wrapper](../tb/rv32_system.v) connects the core to both memory
models. The [memory bench](../tb/tb_rv32_core.v) checks the sum and boundary
programs. A second [testbench](../tb/tb_verify.v) records a per-cycle trace
for the Python reference model. Both use generated files under `sim/`.

### State, reset and memory

- Assert `rst` for at least one rising edge. On that edge, the PC becomes zero. Disable register writes and both data memory enables throughout reset.
- Reads of `x0` return zero. Writes to `x0` have no effect. Registers `x1` through `x31` have no specified reset value. Each test initializes registers before reading them.
- Use separate 256-word instruction and data arrays. Both use byte addresses from `0x000` through `0x3ff`. The last aligned word starts at `0x3fc`. The same numeric address can refer to two independent memories.
- Before using `addr[9:2]` to select a word, the simulation harness must reject unknown, out-of-range or unaligned addresses. Check every active fetch and only enabled data accesses. An untaken branch does not fetch its target.
- IMEM reads at `pc`. DMEM uses the corresponding `dmem_*` ports. When `re = 0`, its read output may be tied to zero. Read and write enables are mutually exclusive.
- An unsupported instruction asserts `illegal`, suppresses writes and data reads and holds the PC. The normal program tests fail on this signal outside reset. The dedicated illegal-instruction test expects it for three cycles. Address faults are checked separately by the harness. This design does not implement architectural traps.

## Decode

Use `instr[6:0]`, `instr[14:12]` and, for register-register instructions, `instr[31:25]`.
A dash marks bits that belong to the immediate and must be ignored for decoding.
The B column selects `rdata2` for `rs2` and the immediate for `imm`.
RW, MR, MW and BR mean `reg_write`, `mem_read`, `mem_write` and `branch`.

| Instruction | Opcode | funct3 | funct7 | alu_op | B | imm_sel | RW | MR | MW | BR |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `ADD` | `0110011` | `000` | `0000000` | `0000` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `SUB` | `0110011` | `000` | `0100000` | `0001` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `AND` | `0110011` | `111` | `0000000` | `0010` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `OR` | `0110011` | `110` | `0000000` | `0011` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `XOR` | `0110011` | `100` | `0000000` | `0100` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `SLL` | `0110011` | `001` | `0000000` | `0101` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `SRL` | `0110011` | `101` | `0000000` | `0110` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `SRA` | `0110011` | `101` | `0100000` | `0111` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `SLT` | `0110011` | `010` | `0000000` | `1000` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `SLTU` | `0110011` | `011` | `0000000` | `1001` | `rs2` | `00` | `1` | `0` | `0` | `00` |
| `ADDI` | `0010011` | `000` | — | `0000` | `imm` | `01` | `1` | `0` | `0` | `00` |
| `LW` | `0000011` | `010` | — | `0000` | `imm` | `01` | `1` | `1` | `0` | `00` |
| `SW` | `0100011` | `010` | — | `0000` | `imm` | `10` | `0` | `0` | `1` | `00` |
| `BEQ` | `1100011` | `000` | — | `0001` | `rs2` | `11` | `0` | `0` | `0` | `01` |
| `BNE` | `1100011` | `001` | — | `0001` | `rs2` | `11` | `0` | `0` | `0` | `10` |

Set `illegal = 0` for every row above. Default unmatched encodings to
`illegal = 1` with all other control signals zero. The internal control codes are local
to this project. Do not use the ALU operation code as an instruction opcode.

### Operand fields

Use the fields only when required by the instruction format. The register file's
`rs1`, `rs2` and `rd` ports connect to `instr[19:15]`, `instr[24:20]` and `instr[11:7]`.

| imm_sel | Format | Concatenate these bits, then sign-extend to 32 bits |
| --- | --- | --- |
| `00` | None | Constant zero |
| `01` | I | `instr[31:20]` |
| `10` | S | `{instr[31:25], instr[11:7]}` |
| `11` | B | `{instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}` |

The branch immediate includes its low zero bit. Adding it to the current PC needs no further shift.

### Core wiring

These expressions describe the intended combinational paths. Use a synchronous
reset inside `pc_reg`, with reset taking priority over `pc_next`.

```text
alu_b       = alu_src_imm ? imm : rdata2
alu.a       = rdata1
alu.b       = alu_b
zero        = (result == 0)
dmem_addr   = result
dmem_wdata  = rdata2
dmem_re     = !rst && !illegal && mem_read
dmem_we     = !rst && !illegal && mem_write
wb_data     = mem_read ? dmem_rdata : result
regfile.we  = !rst && !illegal && reg_write && (rd != 0)
regfile.wdata = wb_data
take_branch = ((branch == 01) && zero) || ((branch == 10) && !zero)
pc_next     = illegal ? pc : (take_branch ? pc + imm : pc + 4)
```

In this pseudocode, branch values `01` and `10` are binary. Encode them as
`2'b01` and `2'b10` in Verilog. On a branch, the ALU subtracts register values
while a separate adder computes the target from the current PC. On `SW`, the ALU
computes the address using the S-immediate and the unmodified second register supplies
the data. On `LW`, the data memory supplies the value written to the destination.

### Selected ALU test cases

Only the low five bits of the second operand select the shift amount. Use signed
operands for arithmetic right shift and signed comparison. Comparisons return a
full 32-bit zero or one. A reserved internal `alu_op` produces zero. The instruction
decoder independently rejects unsupported instructions.

| alu_op | Operation | a (hex) | b (hex) | Expected result (hex) | zero |
| --- | --- | --- | --- | --- | --- |
| 0000 | ADD | ffffffff | 00000001 | 00000000 | 1 |
| 0001 | SUB | 00000000 | 00000001 | ffffffff | 0 |
| 0010 | AND | 0000000c | 0000000a | 00000008 | 0 |
| 0011 | OR | 0000000c | 0000000a | 0000000e | 0 |
| 0100 | XOR | 0000000c | 0000000a | 00000006 | 0 |
| 0101 | SLL | 00000001 | 00000021 | 00000002 | 0 |
| 0110 | SRL | 80000000 | 00000001 | 40000000 | 0 |
| 0111 | SRA | 80000000 | 00000001 | c0000000 | 0 |
| 1000 | SLT | ffffffff | 00000001 | 00000001 | 0 |
| 1001 | SLTU | ffffffff | 00000001 | 00000000 | 1 |

## Small integration program

The [assembly](../tests/sum_1_to_10.S) and [memory image](../tests/sum_1_to_10.hex)
start at PC zero. To print the expected trace from the repository root, run the
four-instruction reference model with Python 3.8 or newer. It uses only the standard library.

```sh
python3 tests/check_sum.py
```

```text
PASS | model | step 33 | SW [0x00000000] = 55 | BNE taken 9/10
```

The trace shows the current PC and next PC in hexadecimal. Register values are decimal
and reflect the state after each instruction. A dash marks an uninitialized register.
Two setup instructions precede ten iterations of `ADD`, `ADDI` and `BNE`. The first store
is instruction 33. At PC `0x10`, the displacement `-8` targets `0x08` until the counter reaches
zero. The final branch falls through to `0x14`. A self-loop at `0x18` is outside the check.

The first write has PC `0x14`, address zero and data `0x00000037`.
The [system bench](../tb/tb_rv32_core.v) checks DMEM after the write settles.
The [full test suite](verification.md) exercises all 15 instruction types,
including arithmetic edge cases, a dependent load and both branch outcomes.

## Primary references

- [RISC-V International, RV32I Base Integer Instruction Set, version 2.1](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html)
- [RISC-V International, RV32/64G instruction listings, RV32I table](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv-32-64g.html)
