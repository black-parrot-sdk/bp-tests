
# Defaults for building in this directory of black-parrot-sdk. The SDK's
# top-level Makefile exports its own settings, which win over these.
BP_DIR         ?= $(abspath $(CURDIR)/..)
BP_INSTALL_DIR ?= $(BP_DIR)/install
CROSS_COMPILE  ?= riscv64-unknown-elf-
export PATH    := $(BP_INSTALL_DIR)/bin:$(PATH)

WITH_MARCH ?= rv64gc
WITH_MABI ?= lp64d

include Makefile.frag

RISCV_GCC           = $(CROSS_COMPILE)gcc
RISCV_OBJDUMP       = $(CROSS_COMPILE)objdump
RISCV_GPP           = $(CROSS_COMPILE)g++
RISCV_GCC_OPTS      = -march=$(WITH_MARCH) -mabi=$(WITH_MABI) --specs=dramfs.specs --specs=perch.specs
RISCV_LINK_OPTS     =

PYTHON              ?= python3
MEM_FAULT_FUZZ_ARGS ?= --seed 1 --count 100

.PHONY: all

vpath %.c   ./src
vpath %.cpp ./src
vpath %.S   ./src
vpath %.py  ./src

all: $(foreach x,$(subst -,_,$(BP_TESTS)),$(x).riscv)

%.riscv: %.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

%.riscv: %.S
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

DEBUG_MODE_TESTS = mprv_debug_page debug_halt_s_mode debug_halt_irq debug_halt_wfi \
  debug_step_addi debug_step_wfi debug_step_mret debug_step_sret debug_step_ecall \
  debug_step_ecall_deleg debug_step_icache_miss debug_ebreaku \
  step_fetch_fault step_jump_wide

$(addsuffix .riscv,$(DEBUG_MODE_TESTS)): %.riscv: %.S
	$(RISCV_GCC) -o $@ $^ -march=$(WITH_MARCH) -mabi=$(WITH_MABI) -mcmodel=medany -nostdlib -nostartfiles -T src/mprv_debug_page.ld

%.riscv: %.cpp
	$(RISCV_GPP) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

paging.riscv: vm_start.S paging.c vm.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS) -nostartfiles

mapping.riscv: vm_start.S mapping.c vm.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS) -nostartfiles

misaligned_instructions_virtual_memory.riscv: vm_start.S misaligned_instructions_virtual_memory.c vm.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS) -nostartfiles

# Reads the L2's configuration from the parameter ROM at boot (libperch_tethered.a)
l2_cache_ops.riscv: RISCV_LINK_OPTS += --specs=perch_tethered.specs

streaming_accelerator_loopback.riscv: streaming_accelerator_loopback.c vdp.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

streaming_accelerator_vdp.riscv: streaming_accelerator_vdp.c vdp.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

streaming_accelerator_vdp_poll.riscv: streaming_accelerator_vdp_poll.c vdp.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

streaming_accelerator_zipline.riscv: streaming_accelerator_zipline.c vdp.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

coherent_accelerator_vdp.riscv: coherent_accelerator_vdp.c vdp.c
	$(RISCV_GCC) -o $@ $^ $(RISCV_GCC_OPTS) $(RISCV_LINK_OPTS)

misaligned_fault.riscv icache_redirect_stale.riscv pte_ppn_oob.riscv mtime_write.riscv clint_32b_access.riscv mem_fault_fuzz.riscv: %.riscv: %.S
	$(RISCV_GCC) -o $@ $^ -march=rv64imafd_zicsr -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -Wl,--no-relax -Tsrc/misaligned_fault.ld

cbo_perm.riscv: %.riscv: %.S
	$(RISCV_GCC) -o $@ $^ -march=rv64imafd_zicsr_zicbom_zicboz -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -Wl,--no-relax -Tsrc/misaligned_fault.ld

mem_fault_fuzz.S: gen_mem_fault_fuzz.py
	$(PYTHON) $< $(MEM_FAULT_FUZZ_ARGS) -o $@

clean:
	rm -f *.riscv mem_fault_fuzz.S
