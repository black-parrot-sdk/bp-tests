// A 32-bit instruction at 0xffff_ffff_ffff_fffe has its second half at VA 0,
//   where the address space wraps: it runs, and with VA 0 unmapped it faults
//   with mepc 0xffff_ffff_ffff_fffe and mtval 0. See canonical_boundary.h.
#define CB_WRAP
#include "canonical_boundary.h"
