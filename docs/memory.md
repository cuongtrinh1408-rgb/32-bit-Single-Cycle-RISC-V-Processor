# Separate instruction and data memories

[System wrapper](../tb/rv32_system.v) · [Instruction memory](../tb/imem.v) · [Data memory](../tb/dmem.v) · [Access checks](../tb/mem_access.v)

The simulation wrapper attaches a 256 × 32-bit instruction ROM and a separate 256 × 32-bit data RAM. PC zero and data address zero select different arrays. Each occupies 1,024 bytes. A read settles within the current cycle. A store commits on a rising edge.

![Yosys view of the CPU and its memory connections](rv32_system_yosys.svg)

## Reproduce

Run from the repository root. Both programs require their external hex images. There is no fallback. The testbench initializes the arrays before releasing reset. CPU reset alone does not erase RAM.

| Command | What it does |
| --- | --- |
| `make -f mem.mk test-mem` | Run the array sweep, original sum and boundary test in Icarus |
| `make -f mem.mk wave-mem` | Open the 100 ns boundary trace at 64 ns |
| `make -f mem.mk show-mem` | Recreate the wrapper schematic in `sim/rv32_system.svg` |
| `make -f mem.mk synth-mem` | Infer DMEM alone, verify the memory parameters and write `sim/dmem.json` |
| `make -f mem.mk prove-mem` | Prove the binary access checks and save `sim/mem-proof.log` |

Expected Icarus output

```text
PASS | memory | 256 IMEM reads | 256 DMEM writes + reads | 14 guard checks
PASS | sum | step 33 | DMEM[0] = 55 | BNE taken 9/10
PASS | roundtrip | DMEM[255] = 41 | DMEM[0] = 42 | x5 = 42
```

The [unit bench](../tb/tb_memory.v) writes every data word and reads the array back in reverse order. It checks distinct ROM values at the same addresses. Ten guard cases use binary values. Four additional cases inject X/Z in Icarus and are omitted under two-state Verilator. Invalid requests never write memory.

## Addressing

The port receives a byte address. An active request must be known, aligned to four bytes and within the window. Bits 9 through 2 select the word only after validation. A fetch is checked on every active CPU edge. With both data enables low the decoder ignores the ALU bus, even when the current arithmetic result lies outside the window. The system bench fails on an illegal instruction or a fault outside reset.

| Byte address | Word | Meaning |
| --- | ---: | --- |
| 0x000 | 0 | First word |
| 0x004 | 1 | Second word |
| 0x3FC | 255 | Final word, covering bytes 1020–1023 |
| 0x002 | — | Misaligned |
| 0x400 | — | Out of range. Truncation alone would select index 0 |

## What to inspect

The [system bench](../tb/tb_rv32_core.v) first runs the [sum image](../tests/sum_1_to_10.hex) through the complete memory path. At 335 ns the first store commits 55 at address zero. The instruction at zero is unchanged. Inspect the separate trace with `gtkwave sim/memory_sum.vcd`.

The [boundary program](../tests/mem_roundtrip.S) uses its own [hex image](../tests/mem_roundtrip.hex). The base register is 1024 and the signed displacement is −4. The resulting effective address is 1020. The table gives values immediately after each rising edge.

| Edge | Operation | Observable result |
| ---: | --- | --- |
| 35 ns | SW | word255 becomes 41 (0x29) |
| 45 ns | LW | x3 receives 41 |
| 55 ns | ADDI | x4 receives 42 (0x2A) |
| 65 ns | SW | word0 becomes 42, instr0 stays 0x40000093 |
| 75 ns | LW | x5 receives 42 |
| 85 ns | BEQ | PC moves from 0x1C to 0x24, skipping the store at 0x20 |
| 95 ns | BEQ | PC stays at 0x24 |

Read dmem_wdata only when dmem_we is high. Compare it at 64 ns with word0 at 66 ns. X values on unused buses or registers before the first write are expected. If the GTKWave layout is missing, open `gtkwave sim/memory.vcd tb/memory.gtkw` and select Zoom Fit.

## Scope of the Yosys runs

The diagram shows the actual wrapper wiring with the three instances as black boxes. The [inference script](../scripts/infer_dmem.ys) checks one generic `$mem_v2` cell, 256 entries, 32 bits per entry, one asynchronous read and one clocked write. At this stage the memory is counted under cells. These results describe an isolated inference experiment. No FPGA block RAM or ASIC memory macro has been mapped. The core synthesis target covers only `rv32_core` and its submodules.

The [SAT harness](../formal/check_mem_access.v) checks read/write permissions, fault behavior, mutual exclusion and address reconstruction for binary inputs. It does not verify RAM state or the complete CPU. The simulation tests cover storage behavior and program execution.
