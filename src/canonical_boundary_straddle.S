// A 32-bit instruction at 0x3f_ffff_fffe faults on fetching its second half,
//   with mepc 0x3f_ffff_fffe and mtval 0x40_0000_0000 (black-parrot#1412). See
//   canonical_boundary.h.
#define CB_STRADDLE
#include "canonical_boundary.h"
