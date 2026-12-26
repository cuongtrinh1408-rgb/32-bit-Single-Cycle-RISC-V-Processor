"""Compare cycle-by-cycle CPU observations with an independent Python model."""
import csv
import os
from pathlib import Path
import random
import re
import shlex
import subprocess
import sys
import tempfile
from collections import Counter

from rv32_ref import Event, Machine, OPS

ROOT = Path('sim/verify')
DUT = 'sim/tb_verify.vvp'
DIRECTED = [('compare_signed', 9), ('sum_1_to_10', 33), ('mem_roundtrip', 9),
            ('edge_cases', 27), ('illegal_hold', 5)]


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def load(name):
    words = Path('tests', name + '.hex').read_text().split()
    require(0 < len(words) <= 256 and all(re.fullmatch('[0-9a-fA-F]{8}', w)
                                          for w in words), f'Bad image {name}')
    return [int(w, 16) for w in words]


def stress(seed):
    """128 active instructions. Initialize every source before random use."""
    rng = random.Random(seed)
    code = []
    for d in range(1, 32):
        k = rng.choice([-2048, -1, 1, 31, 32, 33, 2047, rng.randrange(-2048, 2048)])
        code.append((k & 4095) << 20 | d << 7 | 0x13)
    # Use the same eight memory slots repeatedly with x0 as the base.
    for n in range(8):
        code.append((n + 1) << 20 | (n * 4) << 7 | 0x2023)
    while len(code) < 128:
        a, b, d = [rng.randrange(32) for _ in range(3)]
        kind = rng.randrange(16)
        if kind < 10:  # register operations, including SUB and SRA
            f3 = (0, 1, 2, 3, 4, 5, 6, 7, 0, 5)[kind]
            code.append((int(kind >= 8) << 30) | b << 20 | a << 15 |
                        f3 << 12 | d << 7 | 0x33)
        elif kind < 12:
            code.append(rng.randrange(4096) << 20 | a << 15 | d << 7 | 0x13)
        elif kind < 14:
            code.append((rng.randrange(8) * 4) << 20 | d << 7 | 0x2003)
        else:
            code.append(b << 20 | (rng.randrange(8) * 4) << 7 | 0x2023)
    return code + [0x63]  # safe park after the last checked edge


def run(command):
    p = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, timeout=60)
    if p.returncode:
        raise RuntimeError(p.stdout[-1800:] or f'Failed: {command[0]}')
    return p.stdout


def observe(name, words, count, dut=DUT, wave=False):
    image = ROOT / (name + '.hex')
    image.write_text(''.join(f'{w:08x}\n' for w in words + [0] * (256-len(words))))
    command = shlex.split(os.environ.get('VVP', 'vvp')) + [dut, f'+rom={image}',
                                                              f'+steps={count}']
    output = run(command + (['+dump'] if wave else []))
    rows = [s.split()[1:] for s in output.splitlines() if s.startswith('TRACE ')]
    require(len(rows) == count and f'END {count}' in output.splitlines(),
            f'{name}: incomplete simulation, {len(rows)}/{count} rows\n{output[-450:]}')
    return rows


class Mismatch(Exception):
    def __init__(self, name, step, op, pc, field, ref, rtl):
        self.detail = (step, op, pc, field, ref, rtl)
        super().__init__(f'{name} step {step} PC=0x{pc:08x} {op} '
                         f'{field} expected=0x{ref:08x} actual=0x{rtl:08x}')


def check(name, words, actual):
    cpu = Machine(words)
    matched = []
    for step, fields in enumerate(actual, 1):
        op, ref = cpu.step()
        require(len(fields) == len(ref), f'{name} step {step}: malformed trace')
        for field, want, raw in zip(Event._fields, ref, fields):
            require(re.fullmatch('[0-9a-fA-F]+', raw),
                    f'{name} step {step} {op} unknown {field}={raw}')
            got = int(raw, 16)
            if got != want:
                raise Mismatch(name, step, op, ref.pc, field, want, got)
        matched.append((op, Event(*(int(f, 16) for f in fields))))
    return matched, cpu


def endpoints(name, cpu, rows):
    # Fixed anchors catch accidental changes to the programs or the model.
    r, m = cpu.regs, cpu.mem
    illegal = sum(e.illegal for _, e in rows)
    require(illegal == (3 if name == 'illegal_hold' else 0), f'{name}: illegal count')
    if name == 'compare_signed':
        ok = r[3:6] == [1, 0, 1] and m[0] == 1 and cpu.pc == 0x24
        ok = ok and [e.pc for _, e in rows] == [0, 4, 8, 12, 16, 24, 28, 32, 36]
    elif name == 'sum_1_to_10':
        ok = m[0] == 55 and cpu.pc == 24
        ok = ok and [e.taken for op, e in rows if op == 'BNE'] == [1]*9+[0]
    elif name == 'mem_roundtrip':
        ok = (m[255], m[0], r[5], cpu.pc) == (41, 42, 42, 0x24)
    elif name == 'edge_cases':
        ok = r[7:19] == [0x80000000, 0x40000000, 0xc0000000, 2, 0x7fffffff,
                          0x80000000, 0, 0, 0xffffffff, 0x80000000, 1, 0]
        ok = ok and r[31] == m[0] == 0 and m[1] == 0x80000000 and cpu.pc == 0x6c
    elif name == 'illegal_hold':
        ok = cpu.pc == 8 and m[0] == r[1] == 7 and rows[2][1].instr == 0x021080b3
    else:
        ok = cpu.pc == 128*4
    require(ok, f'{name}: fixed program expectation failed')


def verify():
    seed = int(os.environ.get('SEED', '2027'))
    summary = ROOT / 'summary.txt'
    trace = ROOT / 'trace.csv'
    for old in (summary, trace, Path('sim/verify.vcd')):
        if old.exists():
            old.unlink()
    cases = [(n, load(n), k) for n, k in DIRECTED]
    cases += [(f'stress_{i}', stress(seed+i), 128) for i in range(8)]
    counts, branches = Counter(), Counter()
    log = []
    for name, words, k in cases:
        seen = observe(name, words, k, wave=(name == 'compare_signed'))
        rows, cpu = check(name, words, seen)
        endpoints(name, cpu, rows)
        for step, (op, event) in enumerate(rows, 1):
            counts[op] += 1
            if op in ('BEQ', 'BNE'):
                branches[op, event.taken] += 1
            log.append([name, step, op] + ['0x'+x for x in seen[step-1]])
    missing = [op for op in OPS if not counts[op]]
    require(not missing, f'Missing instructions: {missing}')
    for op in ('BEQ', 'BNE'):
        require(branches[op, 0] and branches[op, 1], f'{op}: need both outcomes')
    with trace.open('w', newline='') as out:
        writer = csv.writer(out)
        writer.writerow(['case', 'step', 'op', *Event._fields])
        writer.writerows(log)
    legal = sum(counts[op] for op in OPS)
    lines = ['PASS | compare_signed | x3 = 1 | x4 = 0 | x5 = 1 | DMEM[0] = 1',
             f'PASS | CPU | {len(cases)} programs | {legal} instructions | '
             f'{counts["ILLEGAL"]} illegal hold cycles',
             'PASS | coverage | 15/15 operations | BEQ 2/2 | BNE 2/2']
    details = [f'Base seed {seed}. Stress seeds {seed} through {seed+7}.',
               'Counts include executed park branches. ILLEGAL is counted separately.']
    details += [f'{op:8} {counts[op]:4}' for op in OPS + ('ILLEGAL',)]
    details += [f'{op} taken {branches[op,1]}, not taken {branches[op,0]}'
                for op in ('BEQ', 'BNE')]
    summary.write_text('\n'.join(lines + details) + '\n')
    print('\n'.join(lines))
    print(f'Report | {summary} | {trace} | seed {seed}')


def mutation(sources):
    # Intentionally compile a faulty copy in a new directory. Never edit rtl/.
    index = sources.index('rtl/alu.v')
    src = Path(sources[index]).read_text()
    src, n = re.subn(r"(SLTU:\s*result\s*=\s*\{31'b0,\s*)\(a\s*<\s*b\)",
                     r'\1($signed(a) < $signed(b))', src)
    require(n == 1, 'Expected one unsigned SLTU expression in the lesson 2 ALU')
    words = load('compare_signed')
    with tempfile.TemporaryDirectory(dir=ROOT) as tmp:
        path, exe = Path(tmp)/'alu_bad.v', Path(tmp)/'bad.vvp'
        path.write_text(src)
        sources[index] = str(path)
        run(shlex.split(os.environ.get('IVERILOG', 'iverilog')) +
            ['-g2012', '-Wall', '-s', 'tb_verify', '-o', str(exe)] + sources)
        seen = observe('compare_signed', words, 9, dut=str(exe))
        try:
            check('mutant', words, seen)
        except Mismatch as err:
            if err.detail != (4, 'SLTU', 12, 'wb_data', 0, 1):
                raise
            print('Detected |', err)
            print('PASS | mutation | signed SLTU caught at step 4 | PC = 0x0c')
            return
        raise ValueError('Faulty SLTU was not detected')


if __name__ == '__main__':
    try:
        ROOT.mkdir(parents=True, exist_ok=True)
        if sys.argv[1:2] == ['--mutate']:
            mutation(sys.argv[2:])
        else:
            verify()
    except (Mismatch, ValueError, RuntimeError, OSError, subprocess.TimeoutExpired) as exc:
        sys.exit(f'FAIL | {exc}')
