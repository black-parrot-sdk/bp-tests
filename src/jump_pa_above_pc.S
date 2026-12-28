.section .text
.globl main

# Probe, not a pass/fail requirement for BlackParrot: M-mode bare jumps to
# physical addresses below 2^40 that a 39-bit PC can't hold. Nothing is mapped
# there, so the fetch is an access fault. The spec has mepc and mtval hold
# the target exactly, since it is a valid physical address; this test checks
# that. BlackParrot reports an invalid address instead (see the README).

.macro expect_fetch_fault bit
    la a0, landing
    li t0, 1
    slli t0, t0, \bit
    or a1, a0, t0
    la s1, 1f
    addi s2, s2, 1
    jalr t2, 0(a1)
1:
    bne s2, s3, fail
.endm

main:
    la t0, trap
    csrw mtvec, t0
    li s2, 0
    li s3, 0
    expect_fetch_fault 38
    expect_fetch_fault 39
    j pass

.align 2
trap:
    csrr t0, mcause
    li t1, 1
    bne t0, t1, fail
    csrr t0, mepc
    bne t0, a1, fail
    csrr t0, mtval
    bne t0, a1, fail
    csrw mepc, s1
    addi s3, s3, 1
    mret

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

.align 2
landing:
    j fail
