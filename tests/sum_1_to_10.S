    .section .text
    .option norvc
    .globl _start
_start:
    addi x1, x0, 10     # Counter
    addi x2, x0, 0      # Running sum
loop:
    add  x2, x2, x1
    addi x1, x1, -1
    bne  x1, x0, loop   # PC 0x10 + (-8) = 0x08
    sw   x2, 0(x0)      # Observe this store in the testbench
park:
    beq  x0, x0, park   # Safety loop if simulation continues
