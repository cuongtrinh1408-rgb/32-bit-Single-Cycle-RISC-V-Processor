# Instruction-by-instruction verification of the single-cycle CPU

This test compares the [CPU and two memory models](../tb/rv32_system.v) with
a separate [Python model](../scripts/rv32_ref.py) of the project's
[15 RV32I instructions](architecture.md#decode). Both machines start at PC zero
with the same program and zeroed data memory. The Python PC evolves from the
machine code and its own state. It never follows the PC reported by the RTL.

## Run from the repository root

Use Python 3.8+ (standard library), GNU Make, Icarus Verilog and VVP.
GTKWave is optional for viewing. The full regression also requires Yosys.
Keep the machine-code images under `tests/`.
The .S files are for reading. Simulation consumes the .hex files directly.

```sh
make -f verify.mk test-verify
make -f verify.mk wave-verify
make -f verify.mk check-all
```

The first command runs 13 programs, each in a fresh simulator process. The
second reruns the suite and opens the 100 ns comparison waveform at 54 ns.
Close GTKWave before reusing that terminal. The third runs the suite, a deliberate
fault in a temporary ALU and the module and integration tests. For a repeatable
second set of stress programs, use `make -f verify.mk test-verify SEED=42`.
The default base seed is 2027. Each invocation replaces its generated traces in
`sim/verify/`. Run one suite at a time.

## What a passing run checks

| Input | Legal instructions | Check |
| --- | ---: | --- |
| [Signed comparison](../tests/compare_signed.S) | 9 | Compare the same operands both ways, skip a store, read back 1 |
| [Sum](../tests/sum_1_to_10.S) | 33 | Backward BNE taken 9 times out of 10, store 55 |
| [Memory boundary](../tests/mem_roundtrip.S) | 9 | Access byte 1020, write 42 at byte 0 and read it back |
| [Edge cases](../tests/edge_cases.S) | 27 | Overflow, shifts, extreme immediates, x0, x31 and load-to-use |
| [Unsupported encoding](../tests/illegal_hold.S) | 2 | Then observe three cycles with illegal asserted, PC held at 8 and no writes or data reads |
| Eight generated programs | 1,024 | Each initializes all 31 writable registers, then exercises arithmetic and memory with a fixed seed |

The default run compares 1,104 legal instruction executions, including the observed
park branches, and three extra hold cycles. Each of the 15 supported instruction
types executes at least once. BEQ and BNE must each be taken and fall through.
With the default seeds, BEQ has five taken and one fall-through. BNE has ten
taken and two fall-throughs. This is functional coverage of specific bins.
Full RV32I compliance, structural coverage and exhaustive program verification
are outside its scope. The invalid encoding exercises a project-specific hold
policy. This implementation has no architectural trap handler.

## Why compare every step?

![Icarus timing trace, 25 to 85 ns. The BNE at 0x10 skips 0x14.](compare_signed.svg)

The bit pattern 0xFFFFFFFF represents −1 for SLT and 4,294,967,295 for SLTU.
Against 1 the instructions write 1 to x3 and 0 to x4. At 54 ns, take_branch
is high and pc_next is 0x18. At 56 ns the actual PC is 0x18. A spurious store
at 0x14 could be hidden by the following correct store. Checking the PC and
write enables on every edge catches that failure even when the final word is 1.

The [testbench](../tb/tb_verify.v) samples PC, instruction, register and memory
requests at the rising edge. It reads the updated PC and checks every initialized
register and all 256 RAM words 1 ns later. Its shadow arrays track actual writes.
The [checker](../scripts/verify_cpu.py) compares those writes, read data, effective
addresses, control flags and PC transitions with model predictions. Disabled
fields are recorded as zero. Active unknowns or missing trace rows fail the run.
The checker also verifies fixed outcomes for the directed programs.

| Output | How to read it |
| --- | --- |
| `sim/verify/trace.csv` | One observed row per active cycle. Hex values. Step 1 of each case retires at 15 ns |
| `sim/verify/summary.txt` | Seed range, operation counts and branch outcomes |
| `sim/verify.vcd` | Signed comparison only. Use [the GTKWave layout](../tb/verify.gtkw) |
| `sim/verify/*.hex` | The 256-word images supplied to the simulator |
| `sim/verify/regression.txt` | Summary after the individual targets pass. Individual logs are beside it |

## Negative control and regression

`make -f verify.mk check-bug` runs the clean suite and then builds a copy in a
temporary directory under sim/. It changes only the SLTU comparison to signed
in that copy. The source in rtl/ stays untouched. The test accepts exactly one
first mismatch signature, at step 4, PC 0x0C, wb_data 1 instead of 0. An unrelated
compiler failure or a different first mismatch fails the check. The mutation
assumes the unsigned expression in [alu.v](../rtl/alu.v).

```text
PASS | compare_signed | x3 = 1 | x4 = 0 | x5 = 1 | DMEM[0] = 1
PASS | CPU | 13 programs | 1104 instructions | 3 illegal hold cycles
PASS | coverage | 15/15 operations | BEQ 2/2 | BNE 2/2
PASS | mutation | signed SLTU caught at step 4 | PC = 0x0c
PASS | regression | 14 simulation tests | 5 formal targets | 2 synthesis targets
```

The [regression runner](../scripts/regress.py) runs 14 simulation tests
across seven Make targets, the five existing formal targets for the immediate
generator, control, PC, core and memory access logic, then CPU synthesis and
standalone DMEM inference. Each proof retains its original scope and bounds.
The new program suite itself is checked through simulation. All outputs are
local to the project and the suite uses no downloaded tools or Python packages at runtime.
