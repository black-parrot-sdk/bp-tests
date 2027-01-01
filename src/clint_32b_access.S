# Regression for black-parrot #1385 and #1403: RV64 supports naturally aligned
# 32-bit accesses to each half of mtime and mtimecmp, in addition to 64-bit
# ones (Privileged spec, Machine Timer Registers). BlackParrot used to act on
# the low half for either half of mtimecmp, to overwrite both halves on a
# 32-bit write, and to return 0 for the high half of mtime.
#
# The merge is in the register interface that the CLINT shares with the CFG
# registers, so this also checks a 32-bit write to cfg.npc.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.

    .equ CFG_NPC,  0x200010
    .equ MTIMECMP, 0x304000
    .equ MTIMESEL, 0x308000
    .equ MTIME,    0x30bff8

    # s7 holds the number of the case that is running
    .macro CASE n
    li      s7, \n
    .endm

    .macro EXPECT reg, val
    li      t6, \val
    bne     \reg, t6, fail
    .endm

    .section .text.init, "ax"
    .globl _start
_start:
    csrr    t0, mhartid             # hart 0 tests its own tile's registers
park:
    bnez    t0, park
    CASE    1
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    csrw    mie, zero
    li      s0, MTIMECMP
    li      s1, MTIME
    li      s2, MTIMESEL
    li      s3, CFG_NPC

    # mtimecmp reads
    li      t0, 0x4000000123456789
    sd      t0, 0(s0)
    lwu     a0, 0(s0)
    EXPECT  a0, 0x23456789
    CASE    2
    lwu     a0, 4(s0)
    EXPECT  a0, 0x40000001
    CASE    3
    ld      a0, 0(s0)
    EXPECT  a0, 0x4000000123456789

    # mtimecmp writes: each half leaves the other alone
    CASE    4
    li      t0, 7
    sw      t0, 4(s0)
    ld      a0, 0(s0)
    EXPECT  a0, 0x0000000723456789
    CASE    5
    li      t0, 0xdeadbeef
    sw      t0, 0(s0)
    ld      a0, 0(s0)
    EXPECT  a0, 0x00000007deadbeef
    CASE    6
    li      t0, 0x5555aaaa3333cccc
    sd      t0, 0(s0)
    ld      a0, 0(s0)
    EXPECT  a0, 0x5555aaaa3333cccc

    # mtime, with the counter stopped so that the values are exact
    li      t0, 3
    sd      t0, 0(s2)
    .rept 64
    nop
    .endr
    li      t0, 0x1234567800000100
    sd      t0, 0(s1)
    CASE    7
    ld      a0, 0(s1)
    EXPECT  a0, 0x1234567800000100
    CASE    8
    lwu     a0, 4(s1)
    EXPECT  a0, 0x12345678
    CASE    9
    lwu     a0, 0(s1)
    EXPECT  a0, 0x00000100
    CASE    10
    li      t0, 0x9abc
    sw      t0, 4(s1)
    ld      a0, 0(s1)
    EXPECT  a0, 0x00009abc00000100
    CASE    11
    li      t0, 0xffffffff
    sw      t0, 0(s1)
    ld      a0, 0(s1)
    EXPECT  a0, 0x00009abcffffffff

    # Running again, the low half carries into the high half. BlackParrot and
    # Dromajo tick within the nops; a simulator with a slower mtime may not, so
    # wait for the carry
    CASE    12
    li      t0, 1
    sd      t0, 0(s2)
    .rept 64
    nop
    .endr
    li      t1, 0x00009abc
    li      t2, 100000              # fail if mtime doesn't move
1:  lwu     a0, 4(s1)
    bne     a0, t1, 2f
    addi    t2, t2, -1
    bnez    t2, 1b
2:  EXPECT  a0, 0x00009abd

    # cfg.npc: 32-bit accesses reach each half and leave the other alone
    ld      s4, 0(s3)
    li      t0, 0x1234567890
    sd      t0, 0(s3)
    CASE    13
    li      t0, 0x80000010
    sw      t0, 0(s3)
    ld      a0, 0(s3)
    EXPECT  a0, 0x1280000010
    CASE    14
    lwu     a0, 4(s3)
    EXPECT  a0, 0x12
    CASE    15
    li      t0, 0x34
    sw      t0, 4(s3)
    ld      a0, 0(s3)
    EXPECT  a0, 0x3480000010
    sd      s4, 0(s3)

    li      s7, 0                   # PASS
    .align 2
fail:
    li      t0, 0x00102000          # BlackParrot host finish register
    sd      s7, 0(t0)
1:  j       1b
