// Step over ecall in U, delegated to S. dpc = stvec, dcsr.prv = S,
//   scause = 8, sepc = the ecall. Resuming must run the S handler in S.
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, stepped)
  ON_PHASE(3, unexpected)
  la t0, m_trap; csrw mtvec, t0
  la t0, s_trap; csrw stvec, t0
  li t0, 1 << 8; csrw medeleg, t0           // ecall from U goes to S
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  la t0, ecall_instr; csrw CSR_DPC, t0
  DCSR_STEP_TO(PRV_U)
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, s_trap; CHECK_EQ(t0, t1, 'D')
  andi t0, s1, 3; li t1, PRV_S; CHECK_EQ(t0, t1, 'P')
  csrr t0, scause; li t1, 8; CHECK_EQ(t0, t1, 'c')
  csrr t0, sepc; la t1, ecall_instr; CHECK_EQ(t0, t1, 'e')
  li t0, DCSR_STEP; csrc CSR_DCSR, t0
  SET_PHASE(3)
  DRET

ecall_instr:
  ecall
  li a0, 'N'; j fail

s_trap:
  csrr t0, scause       // illegal in U
  li t1, 8; li a0, 'h'; bne t0, t1, fail
probe:
  csrr t0, mscratch     // illegal in S, so this traps to M
  li a0, 'M'; j fail

m_trap:
  csrr t0, mcause; li t1, 2; CHECK_EQ(t0, t1, 'm')
  csrr t0, mepc; la t1, probe; CHECK_EQ(t0, t1, 'p')
  j pass

unexpected:
  li a0, 'U'; j fail

PASS_FAIL
PHASE_DATA
