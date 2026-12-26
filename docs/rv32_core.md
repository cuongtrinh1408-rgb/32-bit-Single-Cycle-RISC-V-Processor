# Single-cycle RV32I subset | Core integration

[Core RTL](../rtl/rv32_core.v) · [Port contract](architecture.md#file-and-port-contract) · [Full Yosys schematic](rv32_core_yosys.svg) · [Assertions](../formal/check_core.v)

The top module `rv32_core` connects the PC, register file, decoder, immediate generator and ALU. It supports 15 instructions. The core has separate instruction and data ports, combinational reads, rising-edge writes and no stalls. The two small test fixtures stay outside synthesis. This version has no traps, interrupts or exception handler.

## Run

Run these commands from the project root in Linux or WSL.

| Command | Output |
| --- | --- |
| `make -f core.mk test-core` | 32 directed probes and the sum program |
| `make -f core.mk wave-core` | GTKWave at 334 ns, just before the store |
| `make -f core.mk show-core` | `sim/rv32_core.svg` and a close-up in `sim/core_wb.svg` |
| `make -f core.mk synth-core` | `sim/core-synth.log` for the core and its five submodules |
| `make -f core.mk prove-core` | `sim/core-proof.log` for the two-step SAT check |

```text
PASS | core_ops | 32 checks
PASS | core_sum | step 33 | SW [0x00000000] = 55 | BNE taken 9/10
```

## The store at 335 ns

The [program bench](../tb/tb_core_sum.v) fetches the seven words of the [sum program](../tests/sum_1_to_10.S) by PC. It loads `tests/sum_1_to_10.hex` when available. The console identifies the embedded copy if the file cannot be opened. Both contain the same seven words. The bench checks the PC, branch decision, memory enables, running total and counter against its own expected sequence. The PC always comes from the DUT.

The first active instruction retires at 15 ns. Two setup instructions and ten passes through a three-instruction loop put SW at step 33. The counter starts at 10. Nine BNE instructions jump back to 0x08. The tenth falls through to 0x14. The next instruction is the self-loop at 0x18.

| Time | PC | Significant event |
| ---: | ---: | --- |
| 304 ns | 0x08 | x2 = 54, x1 = 1 before the last ADD |
| 306 ns | 0x0C | x2 = 55 after the ADD |
| 324 ns | 0x10 | x1 = 0, BNE falls through |
| 334 ns | 0x14 | dmem_we = 1, address = 0, data = 0x37, word0 still equals 0 |
| 336 ns | 0x18 | dmem_we = 0, word0 now equals 0x37 (55 decimal) |

Only inspect the store data when `dmem_we` is high. An X on the inactive write bus can come from an uninitialized register. If the view opens at an unexpected scale, use Zoom Fit and move the marker to 334 ns. To open the trace directly, run `gtkwave sim/core_sum.vcd tb/core_sum.gtkw`.

## Load versus store

![Yosys view of the write-back multiplexer](core_wb_yosys.svg)

SW sends the second register to the write port while the ALU adds the offset to the base. LW selects the memory input for register write-back. In probes 18–20, SW stores 9 at byte address 12, LW loads 9 into x15 and the next ADD yields 10. The directed bench checks a single word at byte address 12. The program bench observes one word at address zero. The [system bench](memory.md) checks the full data memory.

## Verification scope

The [directed bench](../tb/tb_core_ops.v) supplies a new instruction at each probe and checks the following PC and all 31 stored registers after each edge. The reset cases check that existing register values survive reset. Unsupported instructions hold the PC and disable side effects.

| Probes | Checks |
| --- | --- |
| 1–3 | Reset during SW, LW and ADDI |
| 4–17 | ADDI setup plus ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU |
| 18–24 | Store, load, dependent ADD and x0 protection |
| 25–28 | Both outcomes of BEQ and BNE |
| 29–32 | Unsupported MUL and LH, blocked reset-time store, readback |

The SAT harness uses the independent [mask table](../formal/control_spec.v). It checks the illegal flag, both memory enables, mutual exclusion and the next PC over one transition from arbitrary initial architectural state. It uses the ALU result visible on the idle address bus to select a branch. Register contents, ALU arithmetic and the entire program are tested in simulation. A successful bounded proof prints `SAT proof finished - no model found: SUCCESS!`. Full ISA compliance is outside this project's scope.

For Yosys 0.33, the reference run shows 992 register-file storage bits and 32 PC bits in the final design hierarchy. Cell totals can vary by tool and mapping. Synthesis excludes all testbench memories.
