// Step over ecall in S. The trap is taken, then the hart halts before the
//   handler: dpc = mtvec, dcsr.prv = M, mcause = 9, mepc = the ecall.
//   Resuming must run the handler in M.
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
  la t0, ecall_instr; csrw CSR_DPC, t0
  DCSR_STEP_TO(PRV_S)
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, m_trap; CHECK_EQ(t0, t1, 'D')
  andi t0, s1, 3; li t1, PRV_M; CHECK_EQ(t0, t1, 'P')
  csrr t0, mcause; li t1, 9; CHECK_EQ(t0, t1, 'c')
  csrr t0, mepc; la t1, ecall_instr; CHECK_EQ(t0, t1, 'e')
  li t0, DCSR_STEP; csrc CSR_DCSR, t0
  SET_PHASE(3)
  DRET

ecall_instr:
  ecall
  li a0, 'N'; j fail

m_trap:
  csrr t0, mcause       // illegal outside M, so a handler run in S traps again
  li t1, 9; li a0, 'h'; bne t0, t1, fail
  j pass

unexpected:
  li a0, 'U'; j fail

PASS_FAIL
PHASE_DATA
