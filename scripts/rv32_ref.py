"""Instruction-level reference for the 15 operations in docs/architecture.md.

Inputs are machine words only. No RTL control codes, internal nets or RTL
branch decisions feed this model. Unknown registers are rejected on use.
"""
from typing import NamedTuple

MASK = (1 << 32) - 1
# Instruction matches use bits [31:25], [14:12] and [6:0].
REG = {
    0x00000033: 'ADD', 0x40000033: 'SUB', 0x00007033: 'AND',
    0x00006033: 'OR',  0x00004033: 'XOR', 0x00001033: 'SLL',
    0x00005033: 'SRL', 0x40005033: 'SRA', 0x00002033: 'SLT',
    0x00003033: 'SLTU',
}
OTHER = {0x13: 'ADDI', 0x2003: 'LW', 0x2023: 'SW', 0x63: 'BEQ', 0x1063: 'BNE'}
OPS = tuple(REG.values()) + tuple(OTHER.values())


class Event(NamedTuple):
    pc: int
    instr: int
    next_pc: int
    rf_we: int
    rd: int
    wb_data: int
    re: int
    we: int
    addr: int
    data: int
    taken: int
    illegal: int


def signed(n, bits=32):
    return n - (1 << bits) if n >= (1 << (bits - 1)) else n


def arithmetic(op, a, b):
    if op == 'ADD':  return a + b
    if op == 'SUB':  return a - b
    if op == 'AND':  return a & b
    if op == 'OR':   return a | b
    if op == 'XOR':  return a ^ b
    if op == 'SLL':  return a << (b % 32)
    if op == 'SRL':  return a >> (b % 32)
    if op == 'SRA':  return signed(a) >> (b % 32)
    if op == 'SLT':  return int(signed(a) < signed(b))
    if op == 'SLTU': return int(a < b)
    raise ValueError(op)


class Machine:
    def __init__(self, program):
        self.program = program
        self.pc = 0
        self.regs = [0] + [None] * 31
        self.mem = [0] * 256

    def read(self, index):
        value = self.regs[index]
        if value is None:
            raise ValueError(f'PC {self.pc:#x} read uninitialized x{index}')
        return value

    def step(self):
        pc = self.pc
        if pc % 4 or not 0 <= pc // 4 < len(self.program):
            raise ValueError(f'Fetch outside program at {pc:#x}')
        ins = self.program[pc // 4]
        op = REG.get(ins & 0xfe00707f, OTHER.get(ins & 0x707f, 'ILLEGAL'))
        a, b, d = (ins >> 15) & 31, (ins >> 20) & 31, (ins >> 7) & 31
        nxt, value, addr, data, taken = pc + 4, None, 0, 0, False

        if op == 'ILLEGAL':
            nxt = pc
        elif op in ('BEQ', 'BNE'):
            offset = ((ins >> 31) << 12 | ((ins >> 7) & 1) << 11 |
                      ((ins >> 25) & 63) << 5 | ((ins >> 8) & 15) << 1)
            taken = (self.read(a) == self.read(b)) == (op == 'BEQ')
            if taken:
                nxt = pc + signed(offset, 13)
        elif op == 'ADDI':
            value = self.read(a) + signed(ins >> 20, 12)
        elif op in ('SW', 'LW'):
            offset = (ins >> 25) * 32 + d if op == 'SW' else ins >> 20
            addr = (self.read(a) + signed(offset, 12)) & MASK
            if addr % 4 or addr > 1020:
                raise ValueError(f'Bad data address {addr:#x} at PC {pc:#x}')
            if op == 'SW':
                data = self.mem[addr // 4] = self.read(b)
            else:
                data = value = self.mem[addr // 4]
        else:
            value = arithmetic(op, self.read(a), self.read(b))

        write = value is not None and d != 0
        if write:
            self.regs[d] = value & MASK
        self.pc = nxt & MASK
        return op, Event(pc, ins, self.pc, int(write), d if write else 0,
                         self.regs[d] if write else 0, int(op == 'LW'),
                         int(op == 'SW'), addr, data, int(taken), int(op == 'ILLEGAL'))
