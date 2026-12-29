// Step over a jump to an address that doesn't fit: dret with dcsr.step to a
//   jalr whose target is valid in no mode. The step ends when the jalr
//   retires, before anything is fetched from the target, so the hart must come
//   back with cause step and dpc holding the target, with no trap taken.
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
  csrw mcause, zero
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  DCSR_STEP_TO(PRV_M)
  la t0, jump_wide; csrw CSR_DPC, t0
  li s2, TARGET
  SET_PHASE(2)
  DRET

stepped:
  csrr s1, CSR_DCSR
  srli t0, s1, 6; andi t0, t0, 7; li t1, 4; CHECK_EQ(t0, t1, 'C')
  csrr t0, CSR_DPC; CHECK_TARGET(t0, 'D')
  csrr t0, mcause; CHECK_EQ(t0, zero, 'c')
  SET_PHASE(3)
  j pass

.align 2
jump_wide:
  jalr x0, 0(s2)
  li a0, 'J'; j fail

.align 2
handler:
  // Nothing traps
  li a0, 'H'; j fail

unexpected:
  li a0, 'U'; j fail

PASS_FAIL
PHASE_DATA
