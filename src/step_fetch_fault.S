// Step to an address that doesn't fit: dret with dcsr.step to a dpc that is
//   valid in no mode. The fetch there is an instruction access fault (M-mode,
//   bare), and a stepped instruction that traps re-enters Debug Mode before
//   the handler runs: cause step, dpc at mtvec, mcause 1, and mepc and mtval
//   holding the address. (#1411)
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

#define TARGET 0x8000000080001000

// reg holds TARGET, or another address that is valid in no mode with the
//   same bits 37:0 (BlackParrot keeps bits 63:39 set and bit 38 clear)
#define CHECK_TARGET(reg, letter) \
  li a0, letter; li t1, TARGET; xor t2, reg, t1; slli t2, t2, 26; bnez t2, fail; \
  srai t2, reg, 38; beqz t2, fail; addi t2, t2, 1; beqz t2, fail; \
  srli t2, reg, 40; beqz t2, fail

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, stepped)
  ON_PHASE(3, unexpected)
  la t0, handler; csrw mtvec, t0
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  DCSR_STEP_TO(PRV_M)
  li t0, TARGET; csrw CSR_DPC, t0
  csrr t0, CSR_DPC; CHECK_TARGET(t0, 'd')
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; la t1, handler; CHECK_EQ(t0, t1, 'D')
  csrr t0, mcause; li t1, 1; CHECK_EQ(t0, t1, 'c')
  csrr t0, mepc; CHECK_TARGET(t0, 'e')
  csrr t0, mtval; CHECK_TARGET(t0, 't')
  SET_PHASE(3)
  j pass

.align 2
handler:
  // The step stops before the handler
  li a0, 'H'; j fail

unexpected:
  li a0, 'U'; j fail

PASS_FAIL
PHASE_DATA
