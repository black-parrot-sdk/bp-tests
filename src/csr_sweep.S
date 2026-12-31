// csrw/csrr of mepc, sepc, mtval and stval (M-mode) over values with one or
// two bits set or cleared, at every bit position. Build with -DPADDR=<paddr>.
// - valid address (canonical Sv39, or below 2^PADDR): reads back exactly
//   (xepc with bit 0 cleared; assumes C)
// - anything else: reads back as an address valid in no mode, bits 37:0 kept
// - writing back what was read changes nothing
#ifndef PADDR
#define PADDR 40
#endif
#define VADDR 39

.option norvc
.section .text
.globl main

// \got against \exp: exact if \exp is valid, else invalid with low bits kept
.macro prop exp, got
    srai t3, \exp, VADDR-1
    beqz t3, 91f
    addi t4, t3, 1
    beqz t4, 91f
    srli t3, \exp, PADDR
    beqz t3, 91f
    srai t3, \got, VADDR-1
    beqz t3, fail
    addi t4, t3, 1
    beqz t4, fail
    srli t3, \got, PADDR
    beqz t3, fail
    xor t3, \exp, \got
    slli t3, t3, 64-(VADDR-1)
    bnez t3, fail
    j 92f
91:
    bne \exp, \got, fail
92:
.endm

// a0: value written; \exp: what a valid value reads back as
.macro chk csr, exp
    csrw \csr, a0
    csrr t1, \csr
    prop \exp, t1
    csrw \csr, t1
    csrr t2, \csr
    bne t1, t2, fail
.endm

main:
    la t0, fail
    csrw mtvec, t0
    li s2, 0
outer:
    li s3, 0
inner:
    li t0, 1
    sll s4, t0, s2
    sll s5, t0, s3
    or a0, s4, s5
    jal check_all
    neg a0, s4
    xor a0, a0, s5
    jal check_all
    addi a0, s4, -1
    xor a0, a0, s5
    jal check_all
    or a0, s4, s5
    not a0, a0
    jal check_all
    addi s3, s3, 1
    li t0, 64
    blt s3, t0, inner
    addi s2, s2, 1
    blt s2, t0, outer
    j pass

check_all:
    mv a1, a0
    andi a2, a0, -2
    chk mtval, a1
    chk stval, a1
    chk mepc, a2
    chk sepc, a2
    ret

pass:
    li t0, 0x00102000
    sw zero, 0(t0)
1:
    wfi
    j 1b

.balign 4
fail:
    li t0, 0x00102000
    li t1, 1
    sw t1, 0(t0)
2:
    wfi
    j 2b
