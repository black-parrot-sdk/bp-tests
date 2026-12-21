// Halt request while the hart waits in wfi with no interrupt pending.
//   The hart must leave wfi and halt with dpc = the instruction after it
//   (Sdext "Wait for Interrupt Instruction").
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  csrw mie, zero
  SET_PHASE(1)
  HALT_REQ_SET
wfi_instr:
  wfi
after_wfi:
1: j 1b

halted:
  HALT_REQ_CLEAR
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 3; CHECK_EQ(t0, t1, 'C')
  // dpc before after_wfi means the request arrived before wfi: not exercised
  csrr t0, CSR_DPC; la t1, after_wfi; CHECK_EQ(t0, t1, 'E')
  j pass

PASS_FAIL
PHASE_DATA
