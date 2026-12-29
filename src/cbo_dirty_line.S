# Data written to a cache line survives cbo.clean and cbo.flush of that line, which
# write it back (CMO spec). cbo.inval may drop it, so it isn't tested here.
#
# BlackParrot's e_bp_multicore_1_cfg fails case 1: the line reads back as 0. See
# cbo_complete, which fails there for the same reason.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.

    .macro WAIT
    fence
    li      t0, 200
9:
    addi    t0, t0, -1
    bnez    t0, 9b
    .endm

    # Writes the line, operates on an address in its middle, and reads it back
    .macro CASE n, op, val
    li      s7, \n
    la      a0, line\n
    li      a1, \val
    .irp    off, 0, 8, 16, 24, 32, 40, 48, 56
    sd      a1, \off(a0)
    .endr
    WAIT
    addi    a2, a0, 24
    cbo.\op 0(a2)
    WAIT
    .irp    off, 0, 8, 16, 24, 32, 40, 48, 56
    ld      t0, \off(a0)
    bne     t0, a1, fail
    .endr
    .endm

    .section .text
    .option arch, +zicbom
    .globl main
main:
    li      s7, 99
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    CASE    1, clean, 0x1111
    CASE    2, flush, 0x2222

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b

    .section .bss
    .irp n, 1, 2
    .balign 64
line\n:
    .space  64
    .endr
