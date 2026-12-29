// A halt request and an enabled M interrupt pending in the same cycle (here,
//   right after dret). The halt must not take the M trap halfway: mcause,
//   mepc and mstatus.MIE are unchanged, and the interrupt is taken after resume.
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, halted_again)
  ON_PHASE(3, unexpected)
  la t0, m_trap; csrw mtvec, t0
  li t0, 1 << 3; csrw mie, t0               // MSIE
  li t0, 1 << 3; csrc mstatus, t0           // MIE = 0
  li t0, CLINT_MSIP; li t1, 1; sw t1, 0(t0); lw t1, 0(t0)
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  // Leave the halt request high: after dret it is pending together with MSI
  li t0, 1 << 3; csrs mstatus, t0           // MIE = 1 (masked in Debug Mode)
  la t0, sentinel; csrw mepc, t0
  csrw mcause, zero
  la t0, spin; csrw CSR_DPC, t0
  DCSR_RUN_TO(PRV_M)
  SET_PHASE(2)
  DRET

halted_again:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 3; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, spin; CHECK_EQ(t0, t1, 'D')
  csrr t0, mcause; CHECK_EQ(t0, zero, 'c')
  csrr t0, mepc; la t1, sentinel; CHECK_EQ(t0, t1, 'e')
  csrr t0, mstatus; andi t0, t0, 1 << 3; li t1, 1 << 3; CHECK_EQ(t0, t1, 'I')
  HALT_REQ_CLEAR
  SET_PHASE(3)
  DRET

spin:
  j spin

m_trap:
  la t0, phase; ld t1, 0(t0); li t2, 3; li a0, 'T'; bne t1, t2, fail
  csrr t0, mcause; li t1, 1; slli t1, t1, 63; ori t1, t1, 3; CHECK_EQ(t0, t1, 'm')
  li t0, CLINT_MSIP; sw zero, 0(t0); lw t1, 0(t0)
  j pass

sentinel:
  li a0, 'S'; j fail

unexpected:
  li a0, 'U'; j fail

PASS_FAIL
PHASE_DATA
