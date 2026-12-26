"""Replay the existing lesson targets, keeping their complete logs under sim/."""
from pathlib import Path
import subprocess
import sys

OUT = Path('sim/verify')
SIM = [('alu', 1), ('regfile', 2), ('imm', 2), ('control', 2),
       ('pc', 2), ('core', 2), ('mem', 3)]
PROOF = ['imm', 'control', 'pc', 'core', 'mem']
SYNTH = ['core', 'mem']


def replay(group, unit, expected=1):
    mk = 'Makefile' if unit == 'alu' else unit + '.mk'
    target = group + '-' + unit
    log = OUT / (target + '.log')
    logfile = Path('sim') / (unit + ('-proof.log' if group == 'prove' else '-synth.log'))
    before = logfile.stat().st_mtime_ns if logfile.exists() else None
    result = subprocess.run(['make', '-B', '-f', mk, target], text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    output = result.stdout
    # Use the complete Yosys log, including ABC output, for this invocation.
    if (group != 'test' and result.returncode == 0 and logfile.is_file()
            and logfile.stat().st_mtime_ns != before):
        output = logfile.read_text()
    log.write_text(output)
    if group == 'test':
        ok = sum(s.startswith('PASS |') for s in output.splitlines()) == expected
    elif group == 'prove':
        ok = 'SUCCESS!' in output
    elif unit == 'mem':
        ok = 'PASS | dmem | 256 x 32 bits | 1 async read | 1 clocked write' in output
    else:
        ok = 'Found and reported 0 problems.' in output and '=== rv32_core ===' in output
        ok = ok and 'End of script.' in output
    if result.returncode or not ok:
        sys.exit(f'FAIL | {target} | see {log}\n{output[-1200:]}')
    print(f'OK   | {target}', flush=True)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    report = OUT / 'regression.txt'
    if report.exists():
        report.unlink()
    for name, count in SIM:
        replay('test', name, count)
    for name in PROOF:
        replay('prove', name)
    for name in SYNTH:
        replay('synth', name)
    line = (f'PASS | regression | {sum(k for _, k in SIM)} simulation tests | '
            f'{len(PROOF)} formal targets | {len(SYNTH)} synthesis targets')
    report.write_text(line+'\n')
    print(line)
