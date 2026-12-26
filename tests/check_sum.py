"""Run just the sum demo on a small reference model. No hardware simulator needed."""
from pathlib import Path

MASK = 0xFFFF_FFFF


def signed(value, bits):
    sign = 1 << (bits - 1)
    return (value ^ sign) - sign


def run(words):
    # Reject uninitialized register reads instead of assuming a power-up value.
    regs = {0: 0}
    memory = {}
    pc = taken = branches = 0
    print("step  pc    op      x1    x2    next")
    for step in range(1, 65):
        if pc % 4 or not 0 <= pc < len(words) * 4:
            raise ValueError(f"Bad fetch at {pc:#x}")
        insn = words[pc // 4]
        rd, rs1, rs2 = (insn >> 7) & 31, (insn >> 15) & 31, (insn >> 20) & 31
        next_pc = (pc + 4) & MASK
        store = None
        if (insn & 0x707F) == 0x13:  # ADDI
            op = "ADDI"
            value = regs[rs1] + signed(insn >> 20, 12)
            if rd:
                regs[rd] = value & MASK
        elif (insn & 0xFE00707F) == 0x33:  # ADD
            op = "ADD"
            value = regs[rs1] + regs[rs2]
            if rd:
                regs[rd] = value & MASK
        elif (insn & 0x707F) == 0x1063:  # BNE
            op = "BNE"
            offset = ((insn >> 31) << 12) | (((insn >> 7) & 1) << 11)
            offset |= (((insn >> 25) & 63) << 5) | (((insn >> 8) & 15) << 1)
            branches += 1
            if regs[rs1] != regs[rs2]:
                next_pc = (pc + signed(offset, 13)) & MASK
                taken += 1
        elif (insn & 0x707F) == 0x2023:  # SW
            op = "SW"
            offset = ((insn >> 25) << 5) | (insn >> 7 & 31)
            store = ((regs[rs1] + signed(offset, 12)) & MASK, regs[rs2])
        else:
            raise ValueError(f"Unexpected instruction {insn:08x} at {pc:#x}")
        print(f"{step:4}  {pc:04x}  {op:4}  {regs.get(1, '-'):4}  {regs.get(2, '-'):4}    {next_pc:04x}")
        if store is not None:
            address, data = store
            memory[address] = data
            actual = (step, pc, branches, taken, regs[1], memory)
            expected = (33, 0x14, 10, 9, 0, {0: sum(range(1, 11))})
            if actual != expected:
                raise ValueError(f"Observed {actual}, expected {expected}")
            print("PASS | model | step 33 | SW [0x00000000] = 55 | BNE taken 9/10")
            return
        pc = next_pc
    raise TimeoutError("No store within 64 instructions")


if __name__ == "__main__":
    path = Path(__file__).with_name("sum_1_to_10.hex")
    run([int(s, 16) for s in path.read_text(encoding="ascii").split()])
