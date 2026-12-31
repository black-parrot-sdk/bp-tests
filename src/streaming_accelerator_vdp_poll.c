// Regression for black-parrot #1451: a status read that reached the streaming
// VDP right after one of its own scratchpad reads returned vector data instead
// of the status. Software polls until the status isn't 0, so it could take the
// result before it was there.
//
// This starts the accelerator and reads the status after 0 to MAX_NOPS nops,
// which covers the whole run. The status has to be 0 or 1, and the result has
// to be right once it is 1. No vector element is 0 or 1, so that data can't
// pass for a status.

#include <stdint.h>
#include "bp_utils.h"
#include "vdp.h"

#define LEN      8  // longest vector that the accelerator takes
#define MAX_NOPS 40

// Write the start command, run up to MAX_NOPS nops, and read the status
static uint64_t start_and_read_status(uint64_t *csrs, uint64_t nops)
{
  uint64_t status, target;
  __asm__ volatile(
    ".option push                       \n"
    ".option norvc                      \n"
    "  la   %[target], 1f               \n"
    "  slli %[nops], %[nops], 2         \n"
    "  sub  %[target], %[target], %[nops] \n"
    "  sd   %[one], %[start](%[csrs])   \n"
    "  jr   %[target]                   \n"
    "  .rept %[max]                     \n"
    "  nop                              \n"
    "  .endr                            \n"
    "1: ld  %[status], %[stat](%[csrs]) \n"
    ".option pop                        \n"
    : [status] "=r" (status), [target] "=&r" (target), [nops] "+r" (nops)
    : [csrs] "r" (csrs), [one] "r" (1L), [max] "i" (MAX_NOPS)
    , [start] "i" (8*ACCEL_VPD_START_CMD), [stat] "i" (8*ACCEL_VPD_RESP_STATUS)
    : "memory");
  return status;
}

int main(void)
{
  uint64_t *csrs = SACCEL_VDP_BASE_ADDR;
  volatile uint64_t *vec_a = SACCEL_MEM_BASE;
  volatile uint64_t *vec_b = vec_a + LEN;
  volatile uint64_t *result = vec_b + LEN;
  uint64_t core_id;

  __asm__ volatile("csrr %0, mhartid" : "=r" (core_id));
  if (core_id != 0)
    bp_finish(0);

  // Let the core reach the accelerator's scratchpad
  bp_set_mmio_csr32((uint32_t *) CONFIG_REG_HIO_MASK, 0, 1);

  for (uint64_t nops = 0; nops <= MAX_NOPS; nops++) {
    uint64_t expected = 0;
    for (int i = 0; i < LEN; i++) {
      uint64_t a = 0x100 + nops + i;
      uint64_t b = 0x200 + 3*nops + i;
      vec_a[i] = a;
      vec_b[i] = b;
      expected += a*b;
    }
    bp_vdp_config_accelerator(csrs, (uint64_t *) vec_a, (uint64_t *) vec_b, LEN, 0, (uint64_t *) result, 1);

    uint64_t status = start_and_read_status(csrs, nops);
    while (status == 0)
      status = bp_get_mmio_csr64(csrs, ACCEL_VPD_RESP_STATUS);

    if ((status != 1) || (*result != expected))
      bp_finish(1);
  }

  bp_finish(0);
}
