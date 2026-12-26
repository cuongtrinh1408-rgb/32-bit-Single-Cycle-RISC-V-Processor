# 32-bit combinational ALU

[Processor datapath](rv32_datapath.svg) · [Editable source](rv32_datapath.drawio) · [ALU schematic from Yosys](alu_yosys.svg)

The ALU takes two 32-bit operands and a 4-bit internal selector. It returns a 32-bit result and a zero flag.

In the [core](../rtl/rv32_core.v), the first register port supplies operand A. The second operand comes from the second register port or the immediate generator. The load and store paths use ADD to compute byte addresses. BEQ and BNE use the zero flag from SUB. A separate PC adder computes the branch target.

## Run from the repository root

| Command | Tools | Output |
| --- | --- | --- |
| `make test-alu` | Icarus Verilog and VVP | 32 self-checking vectors and `sim/alu.vcd` |
| `make wave-alu` | Icarus Verilog, VVP and GTKWave | Open the waveform after the tests pass |
| `make show-alu` | Yosys and Graphviz | `sim/alu.svg` after process lowering and optimization |
| `make synth-alu` | Yosys | Generic synthesis and structural checks in `sim/alu-synth.log` |

The [testbench](../tb/tb_alu.v) checks both outputs every 10 ns. A mismatch ends simulation with a failing exit code. This interval is a stimulus delay. The [ALU](../rtl/alu.v) has no clock. The Yosys schematic depicts the optimized RTL before mapping to a specific cell library.

## Function codes

| alu_op | Function | Result |
| --- | --- | --- |
| 0000 | ADD | Low 32 bits of a + b |
| 0001 | SUB | Low 32 bits of a − b |
| 0010 | AND | Bitwise AND |
| 0011 | OR | Bitwise OR |
| 0100 | XOR | Bitwise XOR |
| 0101 | SLL | Shift left by b[4:0] |
| 0110 | SRL | Logical right shift by b[4:0] |
| 0111 | SRA | Arithmetic right shift by b[4:0] |
| 1000 | SLT | Signed a < b, extended to 32 bits |
| 1001 | SLTU | Unsigned a < b, extended to 32 bits |
| 1010–1111 | Reserved | Zero by design |

## Read the trace

In GTKWave, add `a`, `b`, `alu_op`, `result` and `zero` under `tb_alu`. Use hexadecimal for buses. There are 26 directed arithmetic, logic, shift and comparison cases plus six reserved-selector checks.

| Interval (ns) | Operation | A | B | Result | Zero |
| --- | --- | --- | --- | --- | --- |
| 0–10 | ADD | 00000007 | 00000005 | 0000000c | 0 |
| 10–20 | SUB | 00000007 | 00000007 | 00000000 | 1 |
| 20–30 | SUB | 00000000 | 00000001 | ffffffff | 0 |
| 30–40 | SRL | 80000000 | 00000001 | 40000000 | 0 |
| 40–50 | SRA | 80000000 | 00000001 | c0000000 | 0 |
| 50–60 | SLT | ffffffff | 00000001 | 00000001 | 0 |
| 60–70 | SLTU | ffffffff | 00000001 | 00000000 | 1 |

At 40 ns the shift switches to arithmetic right shift. The high bit of A is one, so the ALU inserts a one in the vacated bit. At 60 ns the comparison switches from signed to unsigned. The same 32 bits now represent the largest unsigned word.

See [RV32I register-register operations](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html) and the [Yosys show command](https://yosyshq.readthedocs.io/projects/yosys/en/0.40/cmd/show.html).
