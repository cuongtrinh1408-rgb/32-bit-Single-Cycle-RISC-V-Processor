    .section .text
    .option norvc
    .globl _start
_start:
    addi x1, x0, 1024   # Base just above the 1 KiB data window
    addi x2, x0, 41
    sw   x2, -4(x1)     # Byte address 1020, word 255
    lw   x3, -4(x1)
    addi x4, x3, 1      # Use the loaded value immediately
    sw   x4, 0(x0)      # First data word gets 42
    lw   x5, 0(x0)
    beq  x5, x4, park   # Skip the store below on success
    sw   x0, 0(x0)      # Must never execute
park:
    beq  x0, x0, park
