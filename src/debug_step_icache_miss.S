// Step over an instruction whose fetch misses in the I$. The step must end
//   when the instruction retires, not when the miss is replayed:
//   dpc = the next instruction and the instruction ran once.
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, stepped)
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  li s0, 0
  la t0, far_instr; csrw CSR_DPC, t0
  DCSR_STEP_TO(PRV_M)
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, after_far; CHECK_EQ(t0, t1, 'D')
  li t1, 1; CHECK_EQ(s0, t1, 'n')
  j pass

PASS_FAIL

  .balign 4096
far_instr:              // never fetched before the step
  addi s0, s0, 1
after_far:
  li a0, 'N'; j fail

PHASE_DATA
