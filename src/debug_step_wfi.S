// Step over wfi with no interrupt pending. A stepped wfi acts as a nop
//   (Sdext "Single Step"), so the hart halts with dpc = the next instruction.
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, stepped)
  csrw mie, zero
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  la t0, wfi_instr; csrw CSR_DPC, t0
  DCSR_STEP_TO(PRV_M)
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, after_wfi; CHECK_EQ(t0, t1, 'D')
  j pass

wfi_instr:
  wfi
after_wfi:
  li a0, 'N'; j fail

PASS_FAIL
PHASE_DATA
