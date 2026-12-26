    .section .text
    .option norvc
    .globl _start
_start:
    addi x1, x0, 7
    sw   x1, 0(x0)
    .word 0x021080b3       # mul x1,x1,x1 is outside this subset. PC must hold.
    sw   x0, 0(x0)         # must never execute
