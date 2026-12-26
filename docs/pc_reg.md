# Program counter and branch feedback

[RTL](../rtl/pc_reg.v) · [Register test](../tb/tb_pc_reg.v) · [Loop test](../tb/tb_pc_path.v) · [Properties](../formal/check_pc.v) · [Yosys schematic](pc_reg_yosys.svg)

## PC feedback

The [control bench](../tb/tb_control_path.v) injects a PC and instruction for each probe. Here the current PC indexes a small instruction table, and the next address feeds back into a clocked register. Only the clock and reset are external stimuli. The testbench compares against expected addresses without driving them.

The synthesizable module `pc_reg` stores a 32-bit byte address. On a rising edge, `rst = 1` selects zero. With reset low, the register captures `pc_next`. The value before the first reset edge is unspecified. The PC keeps its value between rising edges, including when reset goes high.

The demonstration computes `pc_next` outside the register. This follows the [project architecture](architecture.md#core-wiring).

| Condition in priority order | PC after a rising edge |
| --- | --- |
| Reset asserted | 0 |
| Unsupported instruction | Current PC |
| BEQ with equal operands, or BNE with unequal operands | Current PC + signed byte displacement |
| Otherwise | Current PC + 4 |

The branch displacement includes bit 0. The branch adder consumes the displacement directly. Arithmetic wraps at 32 bits. Holding the PC on unsupported instructions is a project choice. This core subset has no trap handler.

## Run from the project root

| Command | Result |
| --- | --- |
| `make -f pc.mk test-pc` | Run both benches, producing `sim/pc_reg.vcd` and `sim/pc_path.vcd` |
| `make -f pc.mk wave-pc` | Open the loop trace in GTKWave, with the marker at 54 ns |
| `make -f pc.mk show-pc` | Generate `sim/pc_reg.svg` from the register RTL |
| `make -f pc.mk synth-pc` | Save `sim/pc-synth.log` for the register alone |
| `make -f pc.mk prove-pc` | Run temporal induction on the register and save `sim/pc-proof.log` |

```text
PASS | pc_reg | 72 checks
PASS | pc_path | 13 checks
```

The unit test uses eight directed trials and 64 walking-one and walking-zero patterns. Each trial checks edge behavior and stability. Raw patterns exercise the lower two storage bits even though instruction fetches in the demo are word aligned.

## Read the loop trace

The test uses a small lookup function in `tb_pc_path.v`, with no data memory. The first five instructions follow the sum example with the initial loop count shortened to 2. The final sum is 3. The remaining instructions test forward branches, an unsupported instruction and reset. The original 1-to-10 program is unchanged.

| Rising edge | PC before | Action at the edge | PC after |
| ---: | ---: | --- | ---: |
| 5 ns | unknown | Synchronous reset | 0x00 |
| 15 ns | 0x00 | Write x1 = 2 | 0x04 |
| 25 ns | 0x04 | Write x2 = 0 | 0x08 |
| 35 ns | 0x08 | Add 2 to x2 | 0x0C |
| 45 ns | 0x0C | Decrement x1 to 1 | 0x10 |
| 55 ns | 0x10 | BNE taken, x1 differs from x0 | 0x08 |
| 65 ns | 0x08 | Add 1 to x2, giving 3 | 0x0C |
| 75 ns | 0x0C | Decrement x1 to 0 | 0x10 |
| 85 ns | 0x10 | BNE falls through because x1 equals x0 | 0x14 |
| 95 ns | 0x14 | BEQ falls through because x1 differs from x2 | 0x18 |
| 105 ns | 0x18 | BEQ taken, skip the instruction at 0x1C | 0x20 |
| 115 ns | 0x20 | Unsupported MUL, hold the PC and inhibit writes | 0x20 |
| 125 ns | 0x20 | Reset asserted at 120 ns takes effect | 0x00 |

Compare `pc_next` at 54 ns with `pc` at 56 ns. Repeat at 84 and 86 ns. The instruction is FE009CE3 both times. The first comparison produces zero = 0 and the second produces zero = 1. A new instruction drives the combinational path after the edge, so `pc_next` can change immediately. At 122 ns the PC still holds 0x20 even though reset is already high.

At startup, an unknown PC selects the default word, so `illegal` may be high before the first reset edge. The intentional unsupported instruction appears at 0x20 after 105 ns. It prevents register writes. The register file itself has no reset.

If the saved layout does not open, run `gtkwave sim/pc_path.vcd` and choose signals under `tb_pc_path`. Use Zoom Fit for the full 130 ns trace.

## Scope of the checks

Yosys 0.33 mapped `pc_reg` to 32 synchronous-reset flip-flops. The induction harness samples reset and the candidate address, then compares the current PC with the previous sample. It starts checking once a sample exists and leaves the initial PC unconstrained. A passing run prints `Induction step proven: SUCCESS!`. This proves the two update rules in the single-clock model. The unit test also examines the waveform between edges. The branch logic and temporary instruction lookup are exercised by simulation only.

[RV32I conditional branches](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html) · [Yosys 0.33 SAT and temporal induction](https://yosyshq.readthedocs.io/projects/yosys/en/0.33/cmd/sat.html)
