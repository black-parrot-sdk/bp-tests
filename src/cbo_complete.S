# Regression for BlackParrot hanging on cbo.clean and cbo.inval on configurations
# with coherent L1s (fixed in black-parrot e2ef2ee2): the LCE sent a request for
# cbo.flush only, so the D$ waited forever for the others.
#
# The lines aren't dirty, so every operation leaves their data alone. BlackParrot's
# e_bp_multicore_1_cfg still fails case 1: the operation completes, but the line
# reads back as 0.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.
# The hang never reaches it.

    .macro WAIT
    fence
    li      t0, 200
9:
    addi    t0, t0, -1
    bnez    t0, 9b
    .endm

    .macro CHECK
    ld      t0, 0(a0)
    bne     t0, a1, fail
    .endm

    # On a line that isn't present, and then on one that is
    .macro CASE n, op
    li      s7, \n
    la      a0, line\n
    li      a1, 0x1234 + \n
    cbo.\op 0(a0)
    WAIT
    CHECK
    cbo.\op 0(a0)
    WAIT
    CHECK
    .endm

    .section .text
    .option arch, +zicbom
    .globl main
main:
    li      s7, 99
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    CASE    1, clean
    CASE    2, inval
    CASE    3, flush

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b

    .section .data
    .irp n, 1, 2, 3
    .balign 64
line\n:
    .dword  0x1234 + \n
    .endr
    .balign 64
