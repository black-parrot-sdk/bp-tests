// Falling through from 0x3f_ffff_fffc, the last word of the lower half of
//   Sv39, faults at 0x40_0000_0000. See canonical_boundary.h.
#define CB_FALL
#include "canonical_boundary.h"
