// Helpers for the Debug Mode tests (debug_*.S), which check the hart against
//   the Debug spec (Sdext). Build with src/mprv_debug_page.ld.
//
// BlackParrot's test harness has no Debug Module. A hart's halt request is
//   bit 0 of its CLINT debug register, which software sets and clears, and
//   the hart enters Debug Mode at its boot PC (0x80000000, _start). An
//   exception in Debug Mode goes to _start + 8, and _start + 4 is unused. The
//   SDK's Spike and Dromajo model the same.
// Each test keeps a phase counter in memory, and entry dispatches on it. A
//   failed check prints a letter that names it.

#define CLINT_MSIP   0x00300000
#define CLINT_DEBUG  0x0030d000
#define HOST_PUTCHAR 0x00101000
#define HOST_FINISH  0x00102000
#define HOST_SIG     0x00104000

#define CSR_DCSR 0x7b0
#define CSR_DPC  0x7b1
#define DRET     .word 0x7b200073

#define DCSR_PRV_MASK   0x3
#define DCSR_STEP       (1 << 2)
#define DCSR_CAUSE(x)   (((x) >> 6) & 0x7)

#define PRV_U 0
#define PRV_S 1
#define PRV_M 3

// Raise and clear this hart's halt request. The load after the clear waits for
//   the CLINT, so the request is low before the next instruction.
#define HALT_REQ_SET   li t0, CLINT_DEBUG; li t1, 1; sd t1, 0(t0)
#define HALT_REQ_CLEAR li t0, CLINT_DEBUG; sd zero, 0(t0); ld t1, 0(t0)

#define SET_PHASE(n)   la t0, phase; li t1, n; sd t1, 0(t0); fence rw, rw

// If phase == n, go to label
#define ON_PHASE(n, label) la t0, phase; ld t1, 0(t0); li t2, n; beq t1, t2, label

// Fail with a letter that names the failed check
#define CHECK_EQ(ra, rb, letter) li a0, letter; bne ra, rb, fail

// mstatus.MPP = mode (in t0..t2)
#define SET_MPP(mode) li t1, 3 << 11; csrc mstatus, t1; li t1, (mode) << 11; csrs mstatus, t1

// dcsr: step and prv
#define DCSR_STEP_TO(prv) csrr t0, CSR_DCSR; li t1, DCSR_PRV_MASK | DCSR_STEP; not t1, t1; and t0, t0, t1; ori t0, t0, DCSR_STEP | (prv); csrw CSR_DCSR, t0
#define DCSR_RUN_TO(prv)  csrr t0, CSR_DCSR; li t1, DCSR_PRV_MASK | DCSR_STEP; not t1, t1; and t0, t0, t1; ori t0, t0, (prv); csrw CSR_DCSR, t0

#define DEBUG_VECTORS \
  .section .text.init; \
  .globl _start; \
_start: \
  j entry; \
  j resume_entry; /* unused */ \
  j debug_exception; \
resume_entry: \
  li a0, 'R'; j fail; \
debug_exception: \
  li a0, 'X'; j fail

#define PASS_FAIL \
pass: \
  li t0, HOST_FINISH; sw zero, 0(t0); \
1: j 1b; \
fail: \
  li t0, HOST_PUTCHAR; sw a0, 0(t0); li t1, '\n'; sw t1, 0(t0); \
  li t0, HOST_FINISH; li t1, 1; sw t1, 0(t0); \
2: j 2b

#define PHASE_DATA \
  .section .data; \
  .balign 8; \
phase: .dword 0
