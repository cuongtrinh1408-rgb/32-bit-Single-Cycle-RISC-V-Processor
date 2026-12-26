# Verification and synthesis results

[Run instructions](../README.md#run-the-checks) · [Test design](verification.md) · [Comparison trace](sltu_trace.csv)

Run `make check` with the default seed of 2027. The CPU program suite, individual testbenches and Yosys targets exercise different parts of the design. Their counts are reported separately.

## Program suite

| Workload | Measured result |
| --- | --- |
| Five directed programs | 80 legal instructions, plus three cycles holding PC at 0x08 on unsupported MUL |
| Eight generated programs | Seeds 2027–2034, each running 128 legal instructions |
| Total | 1,104 legal instructions and 3 hold cycles, 1,107 trace rows |
| Arithmetic and control | Each of the 15 supported instruction types executed |
| Branch outcomes | BEQ taken 5 times and untaken once, BNE taken 10 times and untaken twice |
| Sum from 1 to 10 | The first store commits 55 at byte address zero on step 33 |
| Last and first data words | Word 255 holds 41, word 0 and x5 hold 42 |

Counts include the observed self-loop branches. Functional coverage here tracks the implemented operation types and branch outcomes. It makes no claim of complete ISA or structural coverage.

## First divergence

The [checker](../scripts/verify_cpu.py) builds a second ALU in a temporary directory. The mutation changes only the interpretation of the operands in SLTU. In both runs the operands are 0xFFFFFFFF and 1. The [side-by-side trace](sltu_trace.csv) records nine active edges from each run, including what happens after the first error.

| Active edge | Reference RTL | Temporary ALU with signed SLTU |
| --- | --- | --- |
| 4 · 45 ns | x4 receives 0 | x4 receives 1. The checker flags write-back at PC 0x0C |
| 5 · 55 ns | BNE jumps to 0x18 | BNE falls through to 0x14 |
| 6 · 65 ns | SW writes 1 | An unintended SW writes 0xFFFFFFFF |
| 7 · 75 ns | LW reads 1 | The next SW overwrites 0xFFFFFFFF with 1 |
| 9 · 95 ns | PC stays at 0x24 | PC advances to 0x28 |

The final data word agrees at this observation point, even though the PCs differ. The first mismatch occurs before either store. `make -f verify.mk check-bug` accepts the expected mismatch signature only. It leaves [rtl/alu.v](../rtl/alu.v) unchanged.

## Regression

Fourteen simulation tests run across seven Make targets. Examples include 131,072 decoder field combinations, 1,036 register-file checks and a sweep of all 256 positions in each memory model. The individual logs land in `sim/verify/`.

| Formal target | Property and scope |
| --- | --- |
| [Immediate generator](../formal/check_imm.v) | Combinational equivalence to independently constructed immediates |
| [Decoder](../formal/check_control.v) | Control outputs match a mask table and enforce side-effect rules |
| [Program counter](../formal/check_pc.v) | Temporal induction checks synchronous reset and capture of the next PC |
| [Core](../formal/check_core.v) | Two-step SAT check of decode, memory enables and one PC transition, using the ALU result for branch selection |
| [Memory access](../formal/check_mem_access.v) | Binary address alignment, range, read and write exclusion, and fault logic |

These proofs are scoped to the properties above. Program behavior and stored memory contents are checked in simulation.

## Synthesis scope

| Target | Yosys 0.33 reference run |
| --- | --- |
| `make -f core.mk synth-core` | 5,257 generic cells, including 992 enabled register-file flip-flops and 32 synchronous-reset PC flip-flops |
| `make -f mem.mk synth-mem` | One inferred 256 × 32-bit DMEM with one asynchronous read port and one clocked write port |

The first target excludes the testbench memories. The second checks the data memory in isolation before technology mapping. Generic cell counts vary with tool settings. There is no target-specific area, clock frequency or power result.
