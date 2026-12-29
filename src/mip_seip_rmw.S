# Regression for black-parrot #1424: a CSRRS or CSRRC of mip must not copy the
# S-mode external interrupt line into the software-writable SEIP bit.
#
# Reads of mip.SEIP return the software bit ORed with the line, but the
# read-modify-write of CSRRS/CSRRC uses the software bit alone (Privileged spec,
# Machine Interrupt Registers). BlackParrot used to write the ORed value back,
# so SEIP stayed set after the line dropped.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.

    .equ PLIC_S, 0x30c008           # drives the S-mode external interrupt line
    .equ SEIP,   1 << 9
    .equ SSIP,   1 << 1

    # s7 holds the number of the case that is running
    .macro CASE n
    li      s7, \n
    .endm

    # Waits for the write to reach the register, and then for the line to reach mip.
    # Polling mip can't show that the line dropped: SEIP stays set if the test fails.
    .macro LINE val
    li      t0, \val
    sd      t0, 0(s0)
1:
    ld      t1, 0(s0)
    bne     t1, t0, 1b
    li      t1, 64
1:
    addi    t1, t1, -1
    bnez    t1, 1b
    .endm

    # The value that the CSR instruction read (a1) includes the line
    .macro EXPECT_LINE_READ
    andi    t0, a1, SEIP
    beqz    t0, fail
    .endm

    .macro EXPECT_MIP val
    csrr    t0, mip
    andi    t0, t0, SEIP | SSIP
    li      t1, \val
    bne     t0, t1, fail
    .endm

    .section .text
    .globl main
main:
    CASE    1
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    csrw    mie, zero
    csrw    mideleg, zero
    li      s0, PLIC_S
    li      s1, SEIP
    li      s2, SSIP
    LINE    0
    csrw    mip, zero
    EXPECT_MIP 0

    # Changing another bit while the line is high leaves the software SEIP at 0
    CASE    2
    LINE    1
    csrrs   a1, mip, s2
    EXPECT_LINE_READ
    LINE    0
    EXPECT_MIP SSIP

    CASE    3
    LINE    1
    csrrc   a1, mip, s2
    EXPECT_LINE_READ
    LINE    0
    EXPECT_MIP 0

    CASE    4
    LINE    1
    csrrsi  a1, mip, SSIP
    EXPECT_LINE_READ
    LINE    0
    EXPECT_MIP SSIP

    CASE    5
    LINE    1
    csrrci  a1, mip, SSIP
    EXPECT_LINE_READ
    LINE    0
    EXPECT_MIP 0

    # Software can still set SEIP while the line is high, and changing another
    # bit then leaves it at 1
    CASE    6
    LINE    1
    csrrs   a1, mip, s1
    LINE    0
    EXPECT_MIP SEIP

    CASE    7
    LINE    1
    csrrs   a1, mip, s2
    LINE    0
    EXPECT_MIP SEIP | SSIP

    CASE    8
    LINE    1
    csrrc   a1, mip, s1
    LINE    0
    EXPECT_MIP SSIP

    # The same with the line low
    CASE    9
    csrs    mip, s1
    EXPECT_MIP SEIP | SSIP
    csrc    mip, s1
    EXPECT_MIP SSIP

    # CSRRW writes the software bit, whatever the line
    CASE    10
    LINE    1
    csrw    mip, s1
    LINE    0
    EXPECT_MIP SEIP

    CASE    11
    LINE    1
    csrw    mip, zero
    LINE    0
    EXPECT_MIP 0

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b
