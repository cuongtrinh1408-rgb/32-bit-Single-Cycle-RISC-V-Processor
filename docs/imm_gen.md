# RV32I immediate generator

[RTL](../rtl/imm_gen.v) · [Unit test](../tb/tb_imm_gen.v) · [Datapath test](../tb/tb_imm_path.v) · [Yosys schematic](imm_gen_yosys.svg)

The processor subset uses three forms of signed immediates. This combinational module takes a 32-bit instruction and an internal 2-bit format selector. The decoder supplies the selector. The module returns a 32-bit value and has no clock or state.

| imm_sel | Form | Instructions | Bits before sign extension, high to low | Values |
| --- | --- | --- | --- | --- |
| 00 | None | Register operations | Constant zero | 0 |
| 01 | I | ADDI, LW | instr[31:20] | −2048 to 2047 |
| 10 | S | SW | instr[31:25], instr[11:7] | −2048 to 2047 |
| 11 | B | BEQ, BNE | instr[31], instr[7], instr[30:25], instr[11:8], 0 | −4096 to 4094 in steps of 2 |

For a branch, bit 7 of the instruction goes to bit 11 of the offset. The final zero converts the encoded displacement into bytes. Add that offset directly to the current PC. For example, FE009CE3 at PC 0x10 has an offset of −8 and a target of 0x08. The branch decision uses the register comparison on a separate path.

## Reproduce

Run these commands from the repository root.

| Command | Result |
| --- | --- |
| `make -f imm.mk test-imm` | Run both benches with Icarus Verilog |
| `make -f imm.mk wave-imm` | Open the 70 ns datapath trace with the marker at 45 ns |
| `make -f imm.mk show-imm` | Generate `sim/imm_gen.svg` using Yosys and Graphviz |
| `make -f imm.mk synth-imm` | Save the generic synthesis report in `sim/imm-synth.log` |

Run `make -f imm.mk test-imm-unit` to exercise the immediate generator on its own. The standalone test constructs an instruction for every representable immediate in each format and compares the result with the original signed integer. It covers 4,096 values per format plus two NONE cases. These tests cover immediate values for selected register and opcode fields. Full instruction legality belongs to the decoder. The B-format test includes offsets that are valid encodings but would produce misaligned targets for a taken branch in this 32-bit-only core.

```text
PASS | imm_gen | 12290 checks
PASS | imm_gen + regfile + alu | 7 checks
```

## Read the waveform

The bench drives the PC, write enable and format directly. The first five probes replay the start of the [sum example](../tests/sum_1_to_10.S). The final two are independent address probes. The bench has no instruction fetch, branch controller or data memory.

| Sample | Probe | Expected observation |
| ---: | --- | --- |
| 1 ns | ADDI x1, x0, 10 | The ALU produces 10 for x1. |
| 11 ns | ADDI x2, x0, 0 | The ALU produces zero for x2. |
| 21 ns | ADD x2, x2, x1 | The selector outputs zero. The ALU uses the second register and computes 10. |
| 31 ns | ADDI x1, x1, −1 | The immediate is FFFFFFFF. The ALU computes 9. |
| 41 ns | BNE x1, x0, −8 | The ALU subtracts 0 from 9. The branch adder produces 0x08. |
| 51 ns | SW x2, 12(x0) | Address 12, data 10 on the second read port. |
| 61 ns | LW x3, 12(x0) | Address 12. Write-back stays disabled for this address probe. |

Each sample occurs 1 ns after the bench changes its inputs. Writes occur on the rising edge 4 ns later. When the destination is also a source, the read port changes after the edge and the ALU recomputes while the same instruction remains on its inputs. At 35 ns, x1 captures 9. The ALU then shows 8 until the next probe at 40 ns. The second result is never written. A similar effect occurs at 25 ns for x2.

If the layout does not load, open `gtkwave sim/imm_path.vcd` and select signals under `tb_imm_path`.

## Optional combinational proof

Run `make -f imm.mk prove-imm` in Yosys 0.33. The [property module](../formal/check_imm.v) expresses the formats with arithmetic shifts and masks. The RTL uses bit concatenation. Yosys searches for an input on which the two descriptions disagree.

A successful run prints `SAT proof finished - no model found: SUCCESS!` in `sim/imm-proof.log`. The proof covers all binary values of the 32-bit instruction and 2-bit selector under this model. It does not check which selector a decoder will choose, four-state simulation values, memory operations or the complete CPU.

## Reference

[RISC-V International, RV32I v2.1, sections 1.1.2, 1.1.3 and 1.1.5.2](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html)
