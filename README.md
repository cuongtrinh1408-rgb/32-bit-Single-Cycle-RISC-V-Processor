# Single-cycle RISC-V processor

A 32-bit Verilog core implements **15 RV32I instructions**. An independent Python model checks the PC, register writes, memory transactions and branch decisions after each instruction. The default run covers 1,104 legal instruction executions across 13 programs.

[Core RTL](rtl/rv32_core.v) · [Datapath](docs/rv32_datapath.svg) · [Verification results](docs/results.md) · [Python model](scripts/rv32_ref.py)

## Run the checks

From the repository root on Linux or WSL, use GNU Make, Python 3.8+ and Icarus Verilog with VVP. The full check also uses Yosys. The reference run used Yosys 0.33. Machine code is included under [tests](tests/), so no cross-compiler or third-party Python packages are required.

```sh
make test       # CPU programs and trace comparison
make check      # Also run the mutation test, regression, proofs and synthesis
```

The full check includes the program suite. A successful run ends with this line.

```text
PASS | regression | 14 simulation tests | 5 formal targets | 2 synthesis targets
```

## A bug that the final memory value can hide

The [comparison program](tests/compare_signed.S) compares `0xFFFFFFFF` with `1` twice. Signed `SLT` writes 1 to x3. Unsigned `SLTU` writes 0 to x4. At 55 ns, `BNE` skips the store at `0x14` and sends the PC to `0x18`.

![Icarus waveform. The PC changes from 0x10 to 0x18 at 55 ns. The store commits at 65 ns and x5 loads 1 at 75 ns.](docs/compare_signed.svg)

As a negative control, the test compiles a temporary ALU with a signed comparison in `SLTU`. The faulty core takes the wrong path and writes an extra word. The next store overwrites it. **Both nine-cycle runs end with 1 at data address zero.** The checker catches the first incorrect write to x4 at step 4, PC `0x0C`. See the [two traces](docs/sltu_trace.csv) and [first divergence](docs/results.md#first-divergence).

Use `make wave` to inspect the passing trace in GTKWave. The marker starts at 54 ns, just before the branch commits.

## Core architecture

![Single-cycle datapath showing the program counter, decoder, register file, ALU, separate instruction and data memories and write-back path.](docs/rv32_datapath.svg)

| Function | Instructions |
| --- | --- |
| Integer arithmetic and logic | ADD, SUB, ADDI, AND, OR, XOR |
| Shifts and comparisons | SLL, SRL, SRA, SLT, SLTU |
| Word transfers | LW, SW |
| Conditional branches | BEQ, BNE |

The core expects combinational reads and commits writes on a rising edge. The simulation wrapper connects separate 1 KiB instruction and data memories. Unsupported encodings raise `illegal`, hold the PC and disable writes and data reads. This is a teaching subset with no traps, interrupts, cache or pipeline.

## Where to look

| Area | Design and checks |
| --- | --- |
| Datapath | [Architecture](docs/architecture.md) · [Core](docs/rv32_core.md) · [Editable drawing](docs/rv32_datapath.drawio) |
| RTL blocks | [ALU](docs/alu.md) · [Register file](docs/regfile.md) · [Decoder](docs/control.md) · [Immediate generator](docs/imm_gen.md) · [PC](docs/pc_reg.md) |
| System | [Memory models](docs/memory.md) · [Wrapper](tb/rv32_system.v) · [System testbench](tb/tb_verify.v) |
| Verification | [Method](docs/verification.md) · [Programs](tests/) · [Formal properties](formal/) · [Results](docs/results.md) |

The simulator writes `sim/verify/trace.csv` and `sim/verify/summary.txt`. Repeat with a different base seed using `make test SEED=42`. Generated runs stay under `sim/`. The [reference report](docs/results.md) records the default seed and the limits of each check.
