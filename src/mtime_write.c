/*
 * Checks that mtime is writable and that every mtimesel tick source counts.
 * Assumes the bp_tethered testbench, where rt_clk_i is clk_i / 16.
 */
#include <stdint.h>
#include "bp_utils.h"

#define CLINT 0x300000UL
static volatile uint64_t *const mtimecmp = (uint64_t *)(CLINT + 0x4000);
static volatile uint64_t *const mtimesel = (uint64_t *)(CLINT + 0x8000);
static volatile uint64_t *const mtime    = (uint64_t *)(CLINT + 0xbff8);

enum { SEL_CLK = 0, SEL_DS = 1, SEL_RTC = 2, SEL_OFF = 3 };

static int fails = 0;
static volatile int timer_irqs = 0;
static volatile uint64_t trap_mtime = 0;

static inline uint64_t read_mcycle(void)
{
  uint64_t c;
  __asm__ __volatile__ ("csrr %0, mcycle" : "=r" (c));
  return c;
}

static inline uint64_t mtip(void)
{
  uint64_t m;
  __asm__ __volatile__ ("csrr %0, mip" : "=r" (m));
  return (m >> 7) & 1;
}

static void report(char *name, uint64_t v)
{
  bp_print_string(name);
  bp_hprint_uint64(v);
  bp_cprint('\n');
}

static void check(int ok, int id)
{
  if (!ok) {
    report("FAIL check ", id);
    fails++;
  }
}

static void settle(void)
{
  // A CLINT read orders after earlier CLINT writes; then let MTIP propagate
  (void) *mtime;
  for (volatile int i = 0; i < 32; i++);
}

// mtime ticks and mcycle cycles over a busy wait of at least `cycles`
static void measure(uint64_t cycles, uint64_t *ticks, uint64_t *elapsed)
{
  uint64_t c0 = read_mcycle();
  uint64_t t0 = *mtime;
  while (read_mcycle() - c0 < cycles);
  uint64_t t1 = *mtime;
  uint64_t c1 = read_mcycle();
  *ticks = t1 - t0;
  *elapsed = c1 - c0;
}

#pragma GCC push_options
#pragma GCC optimize ("align-functions=16")
void __attribute__((interrupt)) trap_handler(void)
{
  uint64_t mcause, mepc;
  __asm__ __volatile__ ("csrr %0, mcause" : "=r" (mcause));
  if (mcause == ((1ULL << 63) | 7)) {
    timer_irqs++;
    *mtimecmp = ~0ULL;
  } else if (mcause == 2) {
    // Illegal instruction: the csrr time below. Record mtime, as an
    //   M-mode emulation of time would, and skip the instruction
    trap_mtime = *mtime;
    __asm__ __volatile__ ("csrr %0, mepc" : "=r" (mepc));
    __asm__ __volatile__ ("csrw mepc, %0" : : "r" (mepc + 4));
  } else {
    report("unexpected mcause ", mcause);
    bp_finish(1);
  }
}
#pragma GCC pop_options

void main(uint64_t argc, char *argv[])
{
  uint64_t r, ticks, elapsed;

  __asm__ __volatile__ ("csrw mtvec, %0" : : "r" (&trap_handler));
  __asm__ __volatile__ ("csrci mstatus, 8");
  *mtimecmp = ~0ULL;

  // 1: a 64-bit write reads back as the written value plus a few ticks
  const uint64_t big = 0x0000100000000000ULL;
  *mtime = big;
  r = *mtime;
  report("write to read ticks ", r - big);
  check(r >= big && r - big < 100, 1);

  // 2: mtimesel 0 counts every clk_i cycle
  measure(10000, &ticks, &elapsed);
  report("sel 0 ticks  ", ticks);
  report("sel 0 cycles ", elapsed);
  check(ticks + 64 > elapsed && ticks < elapsed + 64, 2);

  // 3: mtime wraps around
  *mtime = ~0ULL;
  r = *mtime;
  report("after wrap ", r);
  check(r < 100, 3);

  // 4: mtimesel 3 stops mtime, and a write while stopped holds exactly
  *mtimesel = SEL_OFF;
  *mtime = 42;
  r = *mtime;
  for (volatile int i = 0; i < 100; i++);
  check(r == 42 && *mtime == 42, 4);

  // 5: MTIP follows mtime writes against mtimecmp
  *mtimecmp = 1000;
  *mtime = 999;
  settle();
  check(!mtip(), 5);
  *mtime = 1000;
  settle();
  check(mtip(), 6);
  *mtime = 0;
  settle();
  check(!mtip(), 7);
  *mtimecmp = ~0ULL;

  // 6: mtimesel 1 (downsampled clk_i) and 2 (rt_clk_i, clk_i / 16 here)
  *mtimesel = SEL_DS;
  measure(16000, &ticks, &elapsed);
  report("sel 1 ticks  ", ticks);
  report("sel 1 cycles ", elapsed);
  check(ticks * 16 + 64 > elapsed && ticks * 16 < elapsed + 64, 8);

  *mtimesel = SEL_RTC;
  measure(16000, &ticks, &elapsed);
  report("sel 2 ticks  ", ticks);
  report("sel 2 cycles ", elapsed);
  check(ticks * 16 + 64 > elapsed && ticks * 16 < elapsed + 64, 9);

  // A write under mtimesel 2 loads, then counts on
  *mtime = big;
  r = *mtime;
  check(r >= big && r - big < 10, 10);
  *mtimesel = SEL_CLK;

  // 7: a write at or above mtimecmp takes the timer interrupt
  *mtimecmp = 0x2000;
  *mtime = 0;
  __asm__ __volatile__ ("csrw mie, %0" : : "r" (1 << 7));
  __asm__ __volatile__ ("csrsi mstatus, 8");
  for (volatile int i = 0; i < 100; i++);
  check(timer_irqs == 0, 11);
  *mtime = 0x2000;
  for (volatile int i = 0; i < 100; i++);
  check(timer_irqs == 1, 12);
  __asm__ __volatile__ ("csrci mstatus, 8");

  // Informational: ticks between an mtime write and an M-mode emulation of
  //   csrr time, which is what the official cp_mtime_write test measures
#ifdef TRAP_SEL
  *mtimesel = TRAP_SEL;
#endif
  *mtime = 42;
  __asm__ __volatile__ ("fence o, i");
  __asm__ __volatile__ ("csrr %0, time" : "=r" (r));
  report("write to trap mtime ticks ", trap_mtime - 42);

  report("failures ", fails);
  bp_finish(fails ? 1 : 0);
}
