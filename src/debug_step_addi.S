// Step over a plain instruction that hits in the I$. The hart must halt
//   after it: dpc = the next instruction, and the instructions after it
//   must not run. (Nothing else in the retire changes the PC.)
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, stepped)
  li s0, 0
  jal ra, addi_instr        // warm the I$ line: s0 = 1, s1 = 1
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  li s0, 0
  li s1, 0
  la t0, addi_instr; csrw CSR_DPC, t0
  DCSR_STEP_TO(PRV_M)
  SET_PHASE(2)
  DRET

stepped:
  csrr s2, CSR_DCSR
  srli t0, s2, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, after_addi; CHECK_EQ(t0, t1, 'D')
  li t1, 1; CHECK_EQ(s0, t1, 'n')
  CHECK_EQ(s1, zero, 'y')     // the next instruction must not have run
  j pass

addi_instr:
  addi s0, s0, 1
after_addi:
  addi s1, s1, 1
  ON_PHASE(2, ran_past)     // only the warm-up call may get here
  ret
ran_past:
  li a0, 'Y'; j fail        // the hart ran past the stepped instruction

PASS_FAIL
PHASE_DATA
