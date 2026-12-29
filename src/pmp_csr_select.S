# Regression for black-parrot #1313 (fixed in #1391): accesses to pmpaddr8 and up
# went to pmpaddr0 and up on configurations with 16 PMP entries.
#
# Gives every pmpaddr its own value, then reads them all back. An entry that isn't
# implemented reads as 0, but some must be: this is for configurations with PMPs.
# The values are multiples of 4 KiB, the PMP grain, below which bits read as 0.
#
# It also covers the read port selecting the entry: BlackParrot takes that from the
# instruction that is retiring, so with PMPs it still fails here.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL. Case 1 is a trap or
# no PMPs, and case n + 2 is pmpaddr<n>.

    .section .text
    .globl main
main:
    li      s7, 1
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    csrw    pmpcfg0, zero           # OFF and unlocked
    csrw    pmpcfg2, zero

    .macro WRITE n
    li      t0, (\n + 1) << 12
    csrw    pmpaddr\n, t0
    .endm
    .macro CHECK n
    li      s7, \n + 2
    csrr    t0, pmpaddr\n
    beqz    t0, 1f
    li      t1, (\n + 1) << 12
    bne     t0, t1, fail
    addi    s1, s1, 1
1:
    .endm

    li      s1, 0                   # entries found
    .irp n, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
    WRITE   \n
    .endr
    .irp n, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
    CHECK   \n
    .endr
    li      s7, 1
    beqz    s1, fail

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b
