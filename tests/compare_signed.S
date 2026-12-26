    .section .text
    .option norvc
    .globl _start
_start:
    addi x1, x0, -1        # 0xffffffff
    addi x2, x0, 1
    slt  x3, x1, x2        # signed:   -1 < 1
    sltu x4, x1, x2        # unsigned: 4294967295 > 1
    bne  x3, x4, store     # PC 0x10 -> 0x18
    sw   x1, 0(x0)         # must be skipped, next SW could mask this bug
store:
    sw   x3, 0(x0)
    lw   x5, 0(x0)
    beq  x5, x4, fail      # false, fall through to park
park:
    beq  x0, x0, park
fail:
    sw   x1, 0(x0)
