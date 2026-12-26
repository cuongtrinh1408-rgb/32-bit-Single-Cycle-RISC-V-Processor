# Control unit for the 15-instruction RV32I subset

[Decoder](../rtl/control.v) · [Unit bench](../tb/tb_control.v) · [Datapath bench](../tb/tb_control_path.v) · [Reference](../formal/control_spec.v) · [Properties](../formal/check_control.v) · [Yosys schematic](control_yosys.svg)

## Datapath test

The decoder drives the controls for the immediate generator, register file and ALU. The bench supplies a 32-bit instruction and a PC for each probe. It also provides a single data word at byte address 12 to check a store followed by a load. A PC register, instruction fetch and full memory arrays are still outside this test.

Run these targets from the repository root.

| Command | Purpose |
| --- | --- |
| `make -f control.mk test-control` | Run the field sweep and the 12 datapath probes |
| `make -f control.mk wave-control` | Open the 120 ns trace with a marker at 45 ns |
| `make -f control.mk show-control` | Build `sim/control.svg` from the decoder RTL |
| `make -f control.mk synth-control` | Save the decoder synthesis report in `sim/control-synth.log` |
| `make -f control.mk prove-control` | Run seven assertions in Yosys and save `sim/control-proof.log` |

```text
PASS | control | 131072 checks
Decode keys | 650 accepted | 130422 rejected
PASS | control + imm_gen + regfile + alu | 12 checks
```

## Decode contract

The internal codes follow the [project control table](architecture.md#decode). The instruction fields come from the [RV32I listings](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv-32-64g.html).

| Signal | Meaning |
| --- | --- |
| `alu_op[3:0]` | 0 to 9 select ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT and SLTU respectively. |
| `imm_sel[1:0]` | 00, 01, 10 and 11 select NONE, I, S and B. |
| `branch[1:0]` | 00 disables branching, 01 requests BEQ and 10 requests BNE. The datapath uses the ALU zero flag to decide whether to take the branch. |
| `alu_src_imm` | Selects the immediate as ALU input B. A branch compares two registers while a separate adder computes PC + immediate. |
| `reg_write` | Requests register write-back. The datapath suppresses writes to x0. |
| `mem_read`, `mem_write` | Enable LW and SW respectively. The load writes the returned word. The store uses the second read port as data. |
| `illegal` | Set for every encoding outside the subset. Other decoder outputs go to zero and the bench holds the next PC at the current address. |

## Coverage

The unit test sweeps each combination of bits 31:25, 14:12 and 6:0 with the remaining bits fixed. Ten register-register operations accept one combination each. ADDI, LW, SW, BEQ and BNE each accept 128 upper fields because those seven bits carry part of an immediate. The resulting 650 accepted combinations describe 15 instructions.

The formal harness leaves all 32 input bits free. It compares the 13 output bits with an independent mask-and-match table and checks side effects, load/store exclusion and branch controls. A successful proof in Yosys 0.33 prints `SAT proof finished - no model found: SUCCESS!`. This is a combinational proof against the reference table. It does not cover the sequential datapath, the complete ISA or unknown logic values.

## Read the trace

| Time | Probe | Expected behavior |
| ---: | --- | --- |
| 5 to 35 ns | First four instructions of the sum program | x1 holds 9 and x2 holds 10 after the fourth write. |
| 45 ns | BNE x1,x0,-8 | 9 differs from 0. The calculated next PC is 0x08. |
| 55 ns | SW x2,12(x0) | Store 10 at byte address 12. The simulated word is uninitialized before this write. |
| 65 ns | LW x3,12(x0) | Address 12 on the ALU output, value 10 on the write-back bus. |
| 75 ns | BEQ x3,x2,+8 | Equal, taken to 0x30. |
| 85 ns | BNE x3,x2,+8 | Equal, fall through to 0x34. |
| 95 ns | BEQ x3,x1,+8 | Unequal, fall through to 0x38. |
| 105 ns | MUL x3,x1,x2 | Outside this subset. No register or memory write, next PC stays at 0x38. |
| 115 ns | SUB x4,x3,x1 | Read x3 again and verify that 10 minus 9 gives 1. |

The first five probes follow the sum program. After checking the target at 45 ns, the bench injects a separate store at PC 0x20. The last SUB is also injected independently. The bench checks `pc_next` without using it to fetch the next instruction. At 25 ns and 35 ns a destination is also a source, so the ALU recomputes after write-back. Inspect 24 ns and 34 ns to see the values about to be written.

If the saved view does not load, open `gtkwave sim/control_path.vcd` and select signals in `tb_control_path`. With a narrow window, use Zoom Fit.
