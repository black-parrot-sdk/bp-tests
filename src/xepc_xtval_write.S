.section .text
.globl main

# Writes to mepc, sepc, mtval and stval (M-mode, bare).
# - A valid address reads back unchanged: canonical Sv39 addresses and
#   physical addresses below 2^40, including ones with bit 38 or 39 set.
# - An address that is valid in no mode may read back as another invalid
#   address, but never as a valid one. Its bits 37:0 are kept.

.macro wr_exact csr, val
    li t0, \val
    csrw \csr, t0
    csrr t1, \csr
    bne t0, t1, fail
.endm

.macro wr_invalid csr, val
    li t0, \val
    csrw \csr, t0
    csrr t1, \csr
    # bits 37:0 kept
    xor t2, t0, t1
    slli t2, t2, 26
    bnez t2, fail
    # bits 63:38 not all equal: not a canonical Sv39 address
    srai t2, t1, 38
    beqz t2, fail
    addi t2, t2, 1
    beqz t2, fail
    # bits 63:40 not all zero: not a physical address
    srli t2, t1, 40
    beqz t2, fail
.endm

.macro check csr
    wr_exact   \csr, 0x0000000080001000
    wr_exact   \csr, 0xffffffff80001000
    wr_exact   \csr, 0x0000004080001000
    wr_exact   \csr, 0x0000008080001000
    wr_invalid \csr, 0x8000000080001000
    wr_invalid \csr, 0x0000010080001000
    wr_invalid \csr, 0x7ffffffffffff000
.endm

main:
    check mepc
    check sepc
    check mtval
    check stval

pass:
    li t0, 0x00102000
    sw zero, 0(t0)
1:
    wfi
    j 1b

fail:
    li t0, 0x00102000
    li t1, 1
    sw t1, 0(t0)
2:
    wfi
    j 2b
