# Regression for BlackParrot's mcycle and minstret being narrower than 64 bits
# (fixed in black-parrot 17a2c059 and 4bae0ce1): the Privileged spec requires
# both to hold 64 bits on every hart.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.

    .equ INHIBIT, (1 << 2) | (1 << 0)   # mcountinhibit.IR and .CY

    # s7 holds the number of the case that is running
    .macro CASE n
    li      s7, \n
    .endm

    .macro HOLDS csr, val
    li      t1, \val
    csrw    \csr, t1
    csrr    t0, \csr
    bne     t0, t1, fail
    .endm

    .section .text
    .globl main
main:
    CASE    1
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0

    # While stopped, the counters read back every bit that was written
    csrw    mcountinhibit, INHIBIT
    .irp csr, mcycle, minstret
    HOLDS   \csr, 0
    HOLDS   \csr, 0xffffffffffffffff
    HOLDS   \csr, 0x0123456789abcdef
    HOLDS   \csr, 0xfedcba9876543210
    li      t1, 1                   # each bit alone
1:
    csrw    \csr, t1
    csrr    t0, \csr
    bne     t0, t1, fail
    slli    t1, t1, 1
    bnez    t1, 1b
    CASE    2
    .endr

    # While counting, a carry goes through to the upper bits
    CASE    3
    li      t1, 0x7fffffffffffffff
    csrw    mcycle, t1
    csrw    minstret, t1
    csrw    mcountinhibit, zero
    nop
    nop
    nop
    nop
    csrw    mcountinhibit, INHIBIT
    csrr    t0, mcycle
    bgez    t0, fail
    CASE    4
    csrr    t0, minstret
    bgez    t0, fail
    csrw    mcountinhibit, zero

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b
