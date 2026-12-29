.section .text
.globl main

# Traps go to the trap vector's read value. Here stvec holds an address that
# no 39-bit PC can hold, so the fetch at a delegated trap is an access fault
# (S-mode, bare), taken in M-mode with mepc and mtval holding stvec's read
# value. A trap vector cut to its low 39 bits goes elsewhere: with bit 39 set
# it runs the alias, which is mapped to code that fails, and with bit 38 set
# the fault reports a different address.
# Written for paddr 40, where stvec keeps bits 39:2, sign-extended:
#   bit 38: 0x40_xxxx_xxxx, a physical address, reads back exactly
#   bit 39: 0x80_xxxx_xxxx reads back as 0xffff_ff80_xxxx_xxxx
# On failure the alias prints A, and a wrong trap prints mcause, mepc and
# mtval.

.macro expect_tvec_fault bit
    la a0, alias
    li t0, 1
    slli t0, t0, \bit
    or t0, a0, t0
    csrw stvec, t0
    csrr a1, stvec
    la s1, 1f
    addi s2, s2, 1
    # mret to U-mode, whose ecall is delegated to S-mode
    li t0, 3 << 11
    csrc mstatus, t0
    la t0, umode
    csrw mepc, t0
    mret
1:
    bne s2, s3, fail
.endm

main:
    la t0, trap
    csrw mtvec, t0
    li t0, 1 << 8
    csrw medeleg, t0
    li s2, 0
    li s3, 0
    expect_tvec_fault 38
    expect_tvec_fault 39
    j pass

.align 2
umode:
    ecall
    j fail

.align 2
trap:
    csrr t0, mcause
    li t1, 1
    bne t0, t1, bad_trap
    csrr t0, mepc
    bne t0, a1, bad_trap
    csrr t0, mtval
    bne t0, a1, bad_trap
    # back to M-mode for the next case
    li t0, 3 << 11
    csrs mstatus, t0
    csrw mepc, s1
    addi s3, s3, 1
    mret

bad_trap:
    li t2, 0x00105000
    li t3, 0x00101000
    li t4, 32
    csrr t0, mcause
    sd t0, 0(t2)
    sb t4, 0(t3)
    csrr t0, mepc
    sd t0, 0(t2)
    sb t4, 0(t3)
    csrr t0, mtval
    sd t0, 0(t2)
    li t4, 10
    sb t4, 0(t3)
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

.align 2
alias:
    li t3, 0x00101000
    li t4, 65
    sb t4, 0(t3)
    li t4, 10
    sb t4, 0(t3)
    j fail
