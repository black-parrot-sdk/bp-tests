.section .text
.globl main
.option norvc

# A jalr right after the load of its target is issued speculatively: it runs a
# stage late, on the loaded rs1, while its rs1 at issue is the stale value.
# Each case puts one kind of address in the stale value and the other in the
# loaded one, in bare M-mode:
#   1. stale doesn't fit, loaded fits: the jump just runs
#   2. stale fits, loaded doesn't (0x8000_0000_8000_1000): instruction access
#      fault, mepc and mtval an invalid address with the target's bits 37:0
#   3. loaded is a valid physical address a 39-bit PC can't hold
#      (bit PADDR-1 set, 0x80_8000_1000 at the default 40): instruction access
#      fault, mepc and mtval exact. With PADDR <= 39 there is none, and the
#      same 0x80_8000_1000 is valid in no mode: mepc and mtval invalid
# Build with -DPADDR=<paddr> (default 40).
# A speculative jalr retires only when its target was predicted (otherwise it
# replays, no longer speculative), so the cases run for several rounds: the
# first trains the branch predictor and the dcache.

#ifndef PADDR
#define PADDR 40
#endif
#if PADDR >= 40
#define CASE3_ADDR ((1 << (PADDR-1)) | 0x80001000)
#define CASE3_EXACT CASE3_ADDR
#else
#define CASE3_ADDR 0x8080001000
#define CASE3_EXACT 0
#endif

main:
    la t0, trap
    csrw mtvec, t0
    li s2, 0            # faults expected so far
    li s3, 0            # faults taken so far
    li s6, 3            # rounds
round:
    li s5, 0            # the exact mepc expected, or 0 for an invalid one

    # 1
    li t1, 0x8000000080001000
    la a0, ptr_ok
    ld t1, 0(a0)
    jalr x0, 0(t1)
    j fail
case1_ok:
    bne s2, s3, fail

    # 2
    li a2, 0x8000000080001000
    la s1, case2_ok
    addi s2, s2, 1
    la t1, case1_ok
    la a0, ptr_wide
    ld t1, 0(a0)
    jalr x0, 0(t1)
    j fail
case2_ok:
    bne s2, s3, fail

    # 3
    li s5, CASE3_EXACT
    li a2, CASE3_ADDR
    la s1, case3_ok
    addi s2, s2, 1
    la t1, case1_ok
    la a0, ptr_pa
    ld t1, 0(a0)
    jalr x0, 0(t1)
    j fail
case3_ok:
    bne s2, s3, fail
    addi s6, s6, -1
    bnez s6, round
    j pass

.align 2
trap:
    # no fault was expected
    beq s2, s3, fail
    csrr t0, mcause
    li t1, 1
    bne t0, t1, fail
    csrr t0, mepc
    csrr t2, mtval
    bne t0, t2, fail
    beqz s5, 1f
    bne t0, s5, fail
    j 2f
1:
    xor t1, t0, a2
    slli t1, t1, 26
    bnez t1, fail
    srai t1, t0, 38
    beqz t1, fail
    addi t1, t1, 1
    beqz t1, fail
2:
    addi s3, s3, 1
    csrw mepc, s1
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

.section .data
.balign 8
ptr_ok:
    .dword case1_ok
ptr_wide:
    .dword 0x8000000080001000
ptr_pa:
    .dword CASE3_ADDR
