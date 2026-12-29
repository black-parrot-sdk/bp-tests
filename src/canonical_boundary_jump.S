// A jal and a taken branch to 0x40_0000_0000, the first address past the
//   lower half of Sv39, fault there. See canonical_boundary.h.
#define CB_JUMP
#include "canonical_boundary.h"
