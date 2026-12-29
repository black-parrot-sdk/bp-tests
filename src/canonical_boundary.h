.section .text
.globl main
.option norvc

# Sv39 code in the last bytes of the lower half, VA 0x3f_ffff_fff0. The next
# address, 0x40_0000_0000, is not canonical: fetching it is an instruction page
# fault, whether it is reached by a jump, a branch or by falling through, and
# a jal there links 0x40_0000_0000. The canonical alias in the low 39 bits,
# 0xffff_ffc0_0000_0000, is mapped to code that fails, so running it is caught.
# mepc and mtval may hold the target or another invalid address with the same
# bits 37:0, never the alias.
#
# A 32-bit instruction at 0x3f_ffff_fffe straddles the end: fetching its second
# half is the page fault, with mepc 0x3f_ffff_fffe and mtval 0x40_0000_0000. A
# 16-bit instruction there runs, and falling through from it faults.
#
# CB_WRAP also maps the blob's megapage at the top of the upper half and the
# alias's at VA 0. A 32-bit instruction at 0xffff_ffff_ffff_fffe has its second
# half at VA 0, where the address space wraps: it runs. With VA 0 unmapped,
# fetching the second half is the page fault, with mepc 0xffff_ffff_ffff_fffe
# and mtval 0.

.equ BLOB_MEGA_PA, 0x80400000    # megapage at VA 0x3f_ffe0_0000
.equ BLOB_PA,      0x805ffff0    # VA 0x3f_ffff_fff0
.equ ALIAS_PA,     0x80600000    # megapage at VA 0xffff_ffc0_0000_0000

# Copy the 4 instructions at \tmpl to the blob, then run from \base + \off,
#   where the blob is at VA 0x3f_ffff_fff0 (and 0xffff_ffff_ffff_fff0 for
#   CB_WRAP). Code there returns through s7
.macro run tmpl, off, base=0x3ffffffff0
    la t0, \tmpl
    li t1, BLOB_PA
    lw t2, 0(t0)
    sw t2, 0(t1)
    lw t2, 4(t0)
    sw t2, 4(t1)
    lw t2, 8(t0)
    sw t2, 8(t1)
    lw t2, 12(t0)
    sw t2, 12(t1)
    fence.i
    li t0, \base + \off
    jr t0
.endm

.macro expect_fault tmpl, off, base=0x3ffffffff0, tval=0x4000000000
    li s4, 12
    li a2, \tval
    la s1, 1f
    mv s7, s8
    addi s2, s2, 1
    run \tmpl, \off, \base
1:
    bne s2, s3, fail
.endm

main:
    la t0, trap
    csrw mtvec, t0
    la s8, fail
    li s2, 0
    li s3, 0
    li s5, 0
    li s6, 0

    # the alias runs jr s8
    li t0, ALIAS_PA
    lw t1, tmpl_land
    li t2, 16
1:
    sw t1, 0(t0)
    addi t0, t0, 4
    addi t2, t2, -1
    bnez t2, 1b

    # root: identity gigapage at 0x80000000, VPN2 0xff -> l1a, VPN2 0x100 -> l1b
    la t0, root_pt
    li t1, 0x200000cf
    sd t1, 16(t0)
    la t1, l1a
    srli t1, t1, 12
    slli t1, t1, 10
    ori t1, t1, 1
    sd t1, 0x7f8(t0)
#ifdef CB_WRAP
    # VPN2 0x1ff -> l1a: the blob's megapage is also at VA 0xffff_ffff_ffe0_0000
    li t2, 0xff8
    add t2, t2, t0
    sd t1, 0(t2)
#endif
    la t1, l1b
    srli t1, t1, 12
    slli t1, t1, 10
    ori t1, t1, 1
    li t2, 0x800
    add t2, t2, t0
    sd t1, 0(t2)
#ifdef CB_WRAP
    # VPN2 0 -> l1b: the alias's megapage is also at VA 0
    sd t1, 0(t0)
#endif
    # l1a VPN1 0x1ff -> megapage BLOB_MEGA_PA; l1b VPN1 0 -> megapage ALIAS_PA
    la t0, l1a
    li t1, ((BLOB_MEGA_PA >> 12) << 10) | 0xcf
    li t2, 0xff8
    add t2, t2, t0
    sd t1, 0(t2)
    la t0, l1b
    li t1, ((ALIAS_PA >> 12) << 10) | 0xcf
    sd t1, 0(t0)

    la t0, root_pt
    srli t0, t0, 12
    li t1, 8
    slli t1, t1, 60
    or t0, t0, t1
    csrw satp, t0
    sfence.vma
    li t0, 3 << 11
    csrc mstatus, t0
    li t0, 1 << 11
    csrs mstatus, t0
    la t0, smode
    csrw mepc, t0
    mret

# Each canonical_boundary_*.S defines one case, CB_JUMP, CB_FALL, CB_LINK,
#   CB_STRADDLE, CB_COMPRESSED or CB_WRAP, and includes this file
#if !defined(CB_JUMP) && !defined(CB_FALL) && !defined(CB_LINK) && !defined(CB_STRADDLE) && !defined(CB_COMPRESSED) && !defined(CB_WRAP)
#error "define CB_JUMP, CB_FALL, CB_LINK, CB_STRADDLE, CB_COMPRESSED or CB_WRAP"
#endif

smode:
#ifdef CB_JUMP
    # a jal from 0x3f_ffff_fff8 to 0x40_0000_0000
    expect_fault tmpl_jal, 8
    # a taken branch from 0x3f_ffff_fff8 to 0x40_0000_0000
    expect_fault tmpl_br, 8
#endif
#ifdef CB_FALL
    # falling through from 0x3f_ffff_fffc
    expect_fault tmpl_fall, 12
#endif
#ifdef CB_LINK
    # a jal at 0x3f_ffff_fffc links 0x40_0000_0000
    la s7, 2f
    li ra, 0
    run tmpl_link, 12
2:
    li t0, 0x4000000000
    bne ra, t0, fail
    bne s2, s3, fail
#endif
#ifdef CB_STRADDLE
    # jalr x0, 0(s8) split at 0x3f_ffff_fffe: its high half goes at the start
    #   of the alias, so running the instruction assembled from the alias fails
    li t0, ALIAS_PA
    li t1, 0x000c
    sh t1, 0(t0)
    # mepc must be the instruction's address exactly (it is valid)
    li s5, 0x3ffffffffe
    expect_fault tmpl_straddle, 8
    li s5, 0
#endif
#ifdef CB_COMPRESSED
    # c.addi at 0x3f_ffff_fffe runs, then falling through faults. The not-taken
    #   branch before it leaves it as a leftover halfword, as the first half of
    #   a 32-bit instruction would be
    li s9, 0
    expect_fault tmpl_compressed, 8
    li t0, 1
    bne s9, t0, fail
#endif
#ifdef CB_WRAP
    # addi s9, s9, 1 split at 0xffff_ffff_ffff_fffe: its high half is at VA 0,
    #   followed by jalr x0, 0(s7)
    li t0, ALIAS_PA
    li t1, 0x001c
    sh t1, 0(t0)
    li t1, 0x8067
    sh t1, 2(t0)
    li t1, 0x000b
    sh t1, 4(t0)
    li s9, 0
    li s4, -1
    la s7, 5f
    run tmpl_wrap, 8, -16
5:
    li t0, 1
    bne s9, t0, fail
    # with VA 0 unmapped, the high half's fetch faults, and mepc and mtval are
    #   exact (both are valid)
    la t0, root_pt
    sd zero, 0(t0)
    sfence.vma
    li s5, -2
    li s6, 1
    expect_fault tmpl_wrap, 8, -16, 0
    li s5, 0
    li s6, 0
    li t0, 1
    bne s9, t0, fail
#endif

    ecall

.align 2
trap:
    csrr t0, mcause
    li t1, 9
    beq t0, t1, done
    bne t0, s4, fail
    csrr t0, mepc
    beqz s5, 3f
    bne t0, s5, fail
    j 4f
3:
    xor t1, t0, a2
    slli t1, t1, 26
    bnez t1, fail
    srai t1, t0, 38
    beqz t1, fail
    addi t1, t1, 1
    beqz t1, fail
4:
    csrr t0, mtval
    beqz s6, 5f
    bne t0, a2, fail
    j 6f
5:
    xor t1, t0, a2
    slli t1, t1, 26
    bnez t1, fail
    srai t1, t0, 38
    beqz t1, fail
    addi t1, t1, 1
    beqz t1, fail
6:
    csrw mepc, s1
    addi s3, s3, 1
    mret

done:
    bne s3, s2, fail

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

# Templates for VA 0x3f_ffff_fff0..fffc
.align 2
tmpl_jal:
    nop
    jalr x0, 0(s7)
    jal x0, .+8
    nop
tmpl_br:
    nop
    jalr x0, 0(s7)
    beq x0, x0, .+8
    nop
tmpl_fall:
    nop
    jalr x0, 0(s7)
    nop
    nop
tmpl_link:
    nop
    jalr x0, 0(s7)
    nop
    jal ra, .-8
tmpl_straddle:
    nop
    jalr x0, 0(s7)
    nop
    .half 0x0001    # c.nop at 0x3f_ffff_fffc
    .half 0x0067    # low half of jalr x0, 0(s8) at 0x3f_ffff_fffe
tmpl_compressed:
    nop
    jalr x0, 0(s7)
    nop
.option push
.option rvc
    c.beqz s1, .+2  # not taken: s1 is the return address
    c.addi s9, 1    # at 0x3f_ffff_fffe
.option pop
tmpl_wrap:
    nop
    jalr x0, 0(s7)
    nop
    .half 0x0001    # c.nop at 0xffff_ffff_ffff_fffc
    .half 0x8c93    # low half of addi s9, s9, 1 at 0xffff_ffff_ffff_fffe
tmpl_land:
    jalr x0, 0(s8)

.section .data
.balign 4096
root_pt:
    .zero 4096
l1a:
    .zero 4096
l1b:
    .zero 4096
