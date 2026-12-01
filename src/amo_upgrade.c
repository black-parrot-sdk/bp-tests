#include <stdint.h>
#include <bp_utils.h>

// AMOs on a line that the I$ and D$ share. Each iteration runs a copy of
//   payload from the line, so the I$ fetches it and the D$ copy is
//   downgraded. The following AMO then needs write permission on a resident
//   block, which the CCE grants as an upgrade with no data. The AMO must
//   still compute on the current value of the counter.

#pragma GCC push_options
#pragma GCC optimize ("align-functions=16")
uint64_t payload(void) {
  return 7;
}
#pragma GCC pop_options

#define N 200
static uint64_t line[8] __attribute__((aligned(64)));

uint64_t main(uint64_t argc, char *argv[]) {
  uint64_t core_id;
  __asm__ volatile("csrr %0, mhartid" : "=r"(core_id));
  if (core_id != 0)
    while (1);

  // payload is 16B-aligned and shorter than 32B; the counter is line[7]
  uint64_t *src = (uint64_t *) payload;
  for (int i = 0; i < 4; i++)
    line[i] = src[i];
  line[7] = 0;
  __asm__ volatile("fence.i" ::: "memory");

  uint64_t (*fn)(void) = (uint64_t (*)(void)) line;
  uint64_t *ctr = &line[7];
  for (uint64_t i = 0; i < N; i++) {
    if (fn() != 7)
      bp_finish(1);
    uint64_t old;
    __asm__ volatile("amoadd.d %0, %2, (%1)" : "=r"(old) : "r"(ctr), "r"(1ULL) : "memory");
    if (old != i) {
      bp_print_string("bad old at ");
      bp_hprint_uint64(i);
      bp_print_string(": ");
      bp_hprint_uint64(old);
      bp_cprint('\n');
      bp_finish(1);
    }
  }
  if (*(volatile uint64_t *) ctr != N)
    bp_finish(1);
  bp_finish(0);
  return 0;
}
