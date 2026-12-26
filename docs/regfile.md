# Two-read, one-write RV32 register file

[RTL](../rtl/regfile.v) · [Unit test](../tb/tb_regfile.v) · [Datapath test](../tb/tb_regfile_alu.v) · [Yosys schematic](regfile_yosys.svg)

## Interface

Each of the two read ports selects one of 32 architectural registers. The read data follows the address without waiting for a clock edge. The only write port samples the destination and data at the rising edge. Reads of x0 return zero, and writes to x0 are discarded. The other 31 registers have no reset value. The tests initialize them before use.

| Signal | Direction | Width | Purpose |
| --- | --- | ---: | --- |
| clk | In | 1 | Rising edge for writes |
| we | In | 1 | Enable the write port |
| rs1, rs2 | In | 5 each | Independent source addresses |
| rd | In | 5 | Destination address |
| wdata | In | 32 | Word to write |
| rdata1, rdata2 | Out | 32 each | Selected source values |

For a read and write of the same register, the port shows the old value before the rising edge. The new value appears after the nonblocking update settles. There is no bypass path. The design stores 31 × 32 = 992 bits because x0 needs no storage.

## Reproduce

Run from the repository root.

| Command | Result |
| --- | --- |
| `make -f regfile.mk test-regfile` | Run the unit test and the two-module test |
| `make -f regfile.mk wave-regfile` | Open the 70 ns datapath example in GTKWave |
| `make -f regfile.mk show-regfile` | Generate `sim/regfile.svg` with Yosys and Graphviz |
| `make -f regfile.mk synth-regfile` | Run generic synthesis and save `sim/regfile-synth.log` |

If the saved waveform layout is unavailable, open `gtkwave sim/regfile_alu.vcd` and select the signals in `tb_regfile_alu`. The longer unit-test trace is in `sim/regfile.vcd`.

## Checks

The standalone bench performs 12 comparisons of both read ports before and after six rising edges. It verifies writes to x0, disabled writes, port order and an overwrite of x5. At 45 ns in this trace, x5 changes from 7 to 12. After filling the 31 writable addresses with distinct words, the bench checks all 1,024 ordered read-address pairs. This covers the address pairs for one data pattern per register.

The second bench connects the two read ports to the ALU and routes its output back to the write port. The bench supplies the control signals directly. The `seed` multiplexer belongs only to the bench and loads the two initial operands. The seven checks in this trace do not require an instruction decoder.

| Rising edge | Operation driven by the bench | Expected state or observation |
| ---: | --- | --- |
| 5 ns | Seed x5 | x5 stores 7 |
| 15 ns | Seed x6 | x6 stores 5 |
| 25 ns | ADD x7, x5, x6 | x7 stores 12 |
| 35 ns | SUB x8, x7, x5 | x7 reads back as 12 and x8 stores 5 |
| 45 ns | SUB x0, x7, x8 | The write bus carries 7 and x0 ignores it |
| 55 ns | Read x0 and x7 with writes disabled | x0 reads 0 and x5 stays 7 |
| 65 ns | Compare x5 with itself by subtraction | Both read ports show 7 and zero is high |

The simulation stops on the first mismatch. Expected completion messages follow.

```text
PASS | regfile | 1036 checks
PASS | regfile + alu | 7 checks
```

## Synthesis

The included schematic was generated after process lowering, optimization and memory collection. Generic synthesis in Yosys 0.33 mapped the writable storage to 992 enabled flip-flops. Cell totals depend on the tool and target. The result does not measure chip area, power or maximum frequency.

[RV32I programmer’s model, RISC-V International](https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html)
