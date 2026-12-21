// dcsr.ebreakm = 1, ebreaku = 0: an ebreak in U must trap to M as a
//   breakpoint exception, not enter Debug Mode.
#include "debug_mode.h"
.option norvc
DEBUG_VECTORS

entry:
  ON_PHASE(1, halted)
  ON_PHASE(2, unexpected)
  la t0, m_trap; csrw mtvec, t0
  SET_PHASE(1)
  HALT_REQ_SET
1: j 1b

halted:
  HALT_REQ_CLEAR
  li t0, (1 << 15) | (1 << 13) | (1 << 12); csrc CSR_DCSR, t0
  li t0, 1 << 15; csrs CSR_DCSR, t0          // ebreakm only
  csrr t0, CSR_DCSR; li t1, (1 << 13) | (1 << 12); and t0, t0, t1; CHECK_EQ(t0, zero, 'r')
  la t0, u_code; csrw CSR_DPC, t0
  DCSR_RUN_TO(PRV_U)
  SET_PHASE(2)
  DRET

u_code:
  ebreak
  li a0, 'N'; j fail

m_trap:
  csrr t0, mcause; li t1, 3; CHECK_EQ(t0, t1, 'c')
  j pass

unexpected:
  li a0, 'B'; j fail      // the U-mode ebreak entered Debug Mode

PASS_FAIL
PHASE_DATA
