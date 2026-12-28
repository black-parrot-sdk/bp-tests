// A 16-bit instruction at 0x3f_ffff_fffe, the last halfword of the lower half of
//   Sv39, runs, and falling through from it faults. See canonical_boundary.h.
#define CB_COMPRESSED
#include "canonical_boundary.h"
