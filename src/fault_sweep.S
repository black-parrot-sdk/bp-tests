// M-mode bare loads, stores and jumps at a DRAM address with bit k set, and
// with bits 63:k set, for each k in PADDR..63. Each is at or above 2^PADDR, so
// it is an access fault (cause 5, 7 or 1). Then jumps with bit k set for each
// k in 38..PADDR-1: valid physical addresses a 39-bit PC can't hold, in host
// I/O, so also an instruction access fault. Build with -DPADDR=<paddr>.
// mtval, and mepc for a jump, hold the address exactly when it is valid
// (canonical Sv39 or below 2^PADDR), else an address valid in no mode with
// bits 37:0 kept. A jump that reaches the low-bit alias fails.
#ifndef PADDR
#define PADDR 40
#endif
#define VADDR 39

.option norvc
.section .text
.globl main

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

// a1: address
.macro data_faults
    li s4, 5
    la s1, 1f
    addi s2, s2, 1
1:
    ld t5, 0(a1)
    bne s2, s3, fail
    li s4, 7
    la s1, 2f
    addi s2, s2, 1
2:
    sd zero, 0(a1)
    bne s2, s3, fail
.endm

.macro fetch_fault
    li s4, 1
    la s1, 3f
    addi s2, s2, 1
    jalr t6, 0(a1)
3:
    bne s2, s3, fail
.endm

main:
    la t0, trap
    csrw mtvec, t0
    li s2, 0
    li s3, 0
    li s5, PADDR
loop:
    li t0, 1
    sll s6, t0, s5
    neg s7, s6
    la a0, buffer
    or a1, a0, s6
    data_faults
    or a1, a0, s7
    data_faults
    la a0, landing
    or a1, a0, s6
    fetch_fault
    or a1, a0, s7
    fetch_fault
    addi s5, s5, 1
    li t0, 64
    blt s5, t0, loop
    // (64-PADDR) * 6 faults
    li t0, 64-PADDR
    li t1, 6
    mul t0, t0, t1
    bne s3, t0, fail
    li s5, VADDR-1
    li s8, PADDR
pa_loop:
    bge s5, s8, pa_done
    li t0, 1
    sll s6, t0, s5
    la a0, landing
    or a1, a0, s6
    fetch_fault
    addi s5, s5, 1
    j pa_loop
pa_done:
    j pass

.align 2
trap:
    csrr t0, mcause
    bne t0, s4, fail
    csrr t1, mtval
    prop a1, t1
    li t0, 1
    bne s4, t0, 4f
    csrr t1, mepc
    prop a1, t1
    csrw mepc, s1
    j 5f
4:
    csrr t1, mepc
    bne t1, s1, fail
    addi t1, t1, 4
    csrw mepc, t1
5:
    addi s3, s3, 1
    mret

.align 2
landing:
    j fail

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

.section .data
.align 3
buffer:
    .dword 0
