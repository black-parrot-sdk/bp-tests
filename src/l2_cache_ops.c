
#include "bp_utils.h"
#include "bp_l2_cache.h"

// Sends each L2 command once; it checks only that they complete. The tag ops
//   use CCE 0, slice 0, bank 0 and way 0, which every configuration has, and
//   flush the line before overwriting its tag

uint64_t data;

int main(int argc, char** argv) {
    uintptr_t addr = ((uintptr_t)&data);

    l2cache_afl(addr);
    l2cache_aflinv(addr);
    l2cache_ainv(addr);
    l2cache_alock(addr);
    l2cache_aunlock(addr);
    l2cache_tagfl(0, 0, 0, 0, 4);
    (void) l2cache_taglv(0, 0, 0, 0, 4);
    (void) l2cache_tagla(0, 0, 0, 0, 4);
    l2cache_tagst(0, 0, 0, 0, 4, 0xdead);

    return 0;
}

