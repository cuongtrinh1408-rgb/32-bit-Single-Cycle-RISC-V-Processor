    .section .text
    .option norvc
    .globl _start
_start:
    addi x1, x0, -1
    addi x2, x0, 1
    addi x3, x0, 31
    addi x4, x0, 33
    addi x5, x0, -2048
    addi x6, x0, 2047
    sll  x7, x2, x3        # 0x80000000
    srl  x8, x7, x4        # shift by 33 & 31 = 1
    sra  x9, x7, x4        # sign extension
    sll  x10, x2, x4
    sub  x11, x7, x2       # 0x7fffffff
    add  x12, x11, x2      # signed overflow wraps
    add  x13, x1, x2       # 0xffffffff + 1 = 0
    and  x14, x5, x6
    or   x15, x5, x6
    xor  x16, x9, x8
    slt  x17, x7, x11
    sltu x18, x7, x11
    addi x0, x0, 99        # the write must be suppressed
    sw   x16, 4(x0)
    lw   x0, 4(x0)         # valid read but no write to x0
    lw   x31, 4(x0)
    xor  x31, x31, x7      # dependent use of x31
    beq  x31, x0, next
    sw   x1, 0(x0)
next:
    bne  x31, x0, fail
    sw   x31, 0(x0)
park:
    beq  x0, x0, park
fail:
    sw   x1, 0(x0)
