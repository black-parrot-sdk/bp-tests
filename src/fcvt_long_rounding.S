# Regression for black-parrot #1380: FCVT.S.L and FCVT.S.LU round once.
#
# BlackParrot used to round the integer to double precision and then again to
# single precision. The first rounding can land exactly on, or move off, a
# single-precision tie, and the second then goes the wrong way.
#
# The program terminates through BlackParrot's host "finish" MMIO register:
# store 0 -> PASS, store the number of the failing case -> FAIL.

    .equ NX, 1

    # Converts val with insn and rounding mode rm, and checks the result and flags
    .macro CVT n, insn, mv, rm, val, result, flags
    li      s7, \n
    li      a0, \val
    csrw    fflags, zero
    \insn   fa0, a0, \rm
    csrr    a2, fflags
    \mv     a1, fa0
    li      t1, \result
    bne     a1, t1, fail
    li      t1, \flags
    bne     a2, t1, fail
    .endm

    .macro S_L n, rm, val, result, flags
    CVT \n, fcvt.s.l, fmv.x.d, \rm, \val, 0xffffffff00000000 | \result, \flags
    .endm
    .macro S_LU n, rm, val, result, flags
    CVT \n, fcvt.s.lu, fmv.x.d, \rm, \val, 0xffffffff00000000 | \result, \flags
    .endm

    .section .text
    .globl main
main:
    li      s7, 99
    la      t0, fail                # any trap fails the running case
    csrw    mtvec, t0
    li      t0, 1 << 13             # mstatus.FS
    csrs    mstatus, t0

    # At 2^60 a single-precision ulp is 2^37, and a double-precision ulp is 2^8

    # Just above the tie between 2^60 and the next single: rounds up. Rounding to
    # double first gives the tie, which goes to even: down
    S_L     1, rne, 0x1000001000000001, 0x5d800001, NX
    S_L     2, rne, -0x1000001000000001, 0xdd800001, NX
    S_LU    3, rne, 0x1000001000000001, 0x5d800001, NX

    # Just below the next tie: rounds down. The double is the tie: up to even
    S_L     4, rne, 0x1000002fffffffff, 0x5d800001, NX
    S_L     5, rne, -0x1000002fffffffff, 0xdd800001, NX
    S_LU    6, rne, 0x1000002fffffffff, 0x5d800001, NX

    # Just below a tie with ties away from zero: rounds down
    S_L     7, rmm, 0x1000000fffffffff, 0x5d800000, NX
    S_LU    8, rmm, 0x1000000fffffffff, 0x5d800000, NX

    # The same above the signed range, where a single-precision ulp is 2^40
    S_LU    9, rne, 0x8000008000000001, 0x5f000001, NX
    S_LU    10, rne, 0x8000017fffffffff, 0x5f000001, NX

    # Exact ties go to even, or away from zero
    S_L     11, rne, 0x1000001000000000, 0x5d800000, NX
    S_L     12, rne, 0x1000003000000000, 0x5d800002, NX
    S_L     13, rmm, 0x1000001000000000, 0x5d800001, NX

    # Directed rounding
    S_L     14, rtz, 0x1000001fffffffff, 0x5d800000, NX
    S_L     15, rup, 0x1000000000000001, 0x5d800001, NX
    S_L     16, rdn, -0x1000000000000001, 0xdd800001, NX
    S_L     17, rdn, 0x1000001fffffffff, 0x5d800000, NX

    # Exact and extreme values
    S_L     18, rne, 0, 0x00000000, 0
    S_L     19, rne, 1, 0x3f800000, 0
    S_L     20, rne, -1, 0xbf800000, 0
    S_L     21, rne, 0x7fffffffffffffff, 0x5f000000, NX
    S_L     22, rne, 0x8000000000000000, 0xdf000000, 0
    S_LU    23, rne, 0x8000000000000000, 0x5f000000, 0
    S_LU    24, rne, 0xffffffffffffffff, 0x5f800000, NX

    # FCVT.D.L and FCVT.D.LU share the converter: ties at 2^53
    CVT     25, fcvt.d.l, fmv.x.d, rne, 0x20000000000001, 0x4340000000000000, NX
    CVT     26, fcvt.d.l, fmv.x.d, rne, 0x20000000000003, 0x4340000000000002, NX
    CVT     27, fcvt.d.lu, fmv.x.d, rne, 0x8000000000000401, 0x43e0000000000001, NX
    CVT     28, fcvt.d.l, fmv.x.d, rne, 0x1fffffffffffff, 0x433fffffffffffff, 0

pass:
    li      s7, 0
    .balign 4
fail:                               # s7 is 0 (pass) or the failing case
    li      t0, 0x00102000
    sw      s7, 0(t0)
1:
    wfi
    j       1b
