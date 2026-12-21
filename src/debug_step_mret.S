// Step over mret (M -> S). dcsr.prv must be S, the mode mret returned to,
//   and resuming must run the mret target in S. (#1359)
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, stepped)
  ON_PHASE(3, unexpected)
  la t0, m_trap; csrw mtvec, t0
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  SET_MPP(PRV_S)
  la t0, s_code; csrw mepc, t0
  la t0, mret_instr; csrw CSR_DPC, t0
  DCSR_STEP_TO(PRV_M)
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, s_code; CHECK_EQ(t0, t1, 'D')
  andi t0, s1, 3; li t1, PRV_S; CHECK_EQ(t0, t1, 'P')
  li t0, DCSR_STEP; csrc CSR_DCSR, t0
  SET_PHASE(3)
  DRET

mret_instr:
  mret

s_code:
  csrr t0, mscratch     // illegal in S, so this traps to M
  li a0, 'M'; j fail

m_trap:
  csrr t0, mcause; li t1, 2; CHECK_EQ(t0, t1, 'c')
  csrr t0, mepc; la t1, s_code; CHECK_EQ(t0, t1, 'e')
  j pass

unexpected:
  li a0, 'U'; j fail

PASS_FAIL
PHASE_DATA
