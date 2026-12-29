# Regression for BlackParrot adding the S-mode external interrupt line to the
# wrong CSR reads (fixed in black-parrot c0f0c4c8): the read port decided whether
# it was reading mip or sip from the instruction that was retiring.
#
# A CSR instruction that waits at issue for older ones to retire hid the bug. Here
# each read is the first instruction of a cold cache line, so nothing older is
# left to wait for.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.

    .equ PLIC_S, 0x30c008           # drives the S-mode external interrupt line
    .equ SEIP,   1 << 9

    .macro READ csr
    j       1f
    .balign 64
1:
    csrr    a1, \csr
    andi    a1, a1, SEIP
    bne     a1, s1, fail
    .endm

    .section .text
    .globl main
main:
    li      s7, 1
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    csrw    mie, zero
    csrw    mip, zero
    li      s0, PLIC_S
    li      s1, SEIP
    csrw    mideleg, s1             # sip.SEIP is visible only when delegated
    li      t0, 1
    sd      t0, 0(s0)
    li      t1, 64                  # wait for the line to reach mip
1:
    addi    t1, t1, -1
    bnez    t1, 1b

    .rept 8
    READ    mip
    .endr
    li      s7, 2
    .rept 8
    READ    sip
    .endr
    sd      zero, 0(s0)

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b
