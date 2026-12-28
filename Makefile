# Entry points for building, simulating and implementing the core

-include config.mk

BUILD     ?= build
RTL_DIR   ?= rtl
RISCV     ?= riscv-none-elf-
SPIKE     ?= spike
SIM       ?= verilator
VERILATOR ?= verilator
VCS       ?= vcs
YOSYS     ?= yosys
RSYNC     ?= rsync
PYTHON    ?= python3

SUITE ?= smoke ui
TEST  ?=
STALL ?= 0,30
SEED  ?= 1
WAVES ?= 0
UNIT  ?=

LIBRELANE_IMAGE ?= ghcr.io/librelane/librelane:3.0.20

TESTS_DIR := third_party/riscv-tests
RTL       := $(wildcard $(RTL_DIR)/*.sv) $(RTL_DIR)/files.f
SW        := $(BUILD)/sw

# ma_data is left out: it needs misaligned access support or a trap handler
smoke_SRCS := $(wildcard sw/tests/*.S)
ui_SRCS    := $(filter-out %/ma_data.S,$(wildcard $(TESTS_DIR)/isa/rv64ui/*.S))
um_SRCS    := $(wildcard $(TESTS_DIR)/isa/rv64um/*.S)
smoke_ISA  := rv64i
ui_ISA     := rv64i_zifencei
um_ISA     := rv64im
SUITES     := smoke ui um

UNITS     := $(or $(UNIT),alu branch_cmp imm_gen regfile decoder)
LINT_TOPS := $(or $(UNIT),rv64_asic_top)

# One module and what it instantiates, so that an unfinished module cannot break the others
MODULE_SRC = $(RTL_DIR)/rv64_pkg.sv $(RTL_DIR)/$*.sv -y $(RTL_DIR)
LINT_SRC   = $(if $(UNIT),$(MODULE_SRC),-F $(RTL_DIR)/files.f)

# Spike and the linker script must agree with the memory in tb/tb_mem.sv
SPIKE_MEM := 0x80000000:0x200000
CFLAGS    := -march=rv64im_zicsr_zifencei -mabi=lp64 -mcmodel=medany -static -nostdlib \
             -nostartfiles -Isw/env/bare -I$(TESTS_DIR)/isa/macros/scalar \
             -T$(TESTS_DIR)/env/p/link.ld

.PHONY: help tests lint unit sim regress sta pnr syn push clean $(addprefix lint-,$(LINT_TOPS))
.DELETE_ON_ERROR:
.SECONDARY:

help:
	@echo "make lint [UNIT=alu]           check one module, or the whole design"
	@echo "make unit [UNIT=alu]           unit tests of the datapath modules"
	@echo "make sim TEST=first [WAVES=1]  one program, compared with Spike"
	@echo "make regress [SUITE='ui um']   whole suites: $(SUITES)"
	@echo "make sta                       sky130 synthesis and timing estimate"
	@echo "make pnr                       sky130 layout"
	@echo "make syn                       SAED32 synthesis with Design Compiler"
	@echo "make push                      copy sources and built tests to REMOTE"
	@echo "Options: STALL=0,30 SEED=1 SIM=verilator|vcs RTL_DIR=rtl BUILD=$(BUILD)"

# Test programs

define suite_rules
$(1)_HEX := $$(patsubst %.S,$(SW)/$(1)/%.hex,$$(notdir $$($(1)_SRCS)))

$(SW)/$(1)/%.elf: $(2)/%.S sw/env/bare/riscv_test.h
	@mkdir -p $$(@D)
	$(RISCV)gcc $(CFLAGS) $$< -o $$@
	$(RISCV)objdump -d $$@ > $$(@:.elf=.dump)
	$(RISCV)nm $$@ | awk '$$$$3 == "tohost" {print $$$$1}' > $$(@:.elf=.tohost)

$(SW)/$(1)/%.hex: $(SW)/$(1)/%.elf $(SW)/$(1)/%.spike scripts/bin2hex.py
	$(RISCV)objcopy -O binary $$< $$(@:.hex=.bin)
	$(PYTHON) scripts/bin2hex.py $$(@:.hex=.bin) $$@

$(SW)/$(1)/%.spike: $(SW)/$(1)/%.elf
	timeout 30 $(SPIKE) --isa=$($(1)_ISA) -m$(SPIKE_MEM) --log-commits --log=$$@ $$<
endef

# Prebuilt tests are used as they are on a machine without the RISC-V tools
ifneq ($(shell command -v $(RISCV)gcc),)
$(eval $(call suite_rules,smoke,sw/tests))
$(eval $(call suite_rules,ui,$(TESTS_DIR)/isa/rv64ui))
$(eval $(call suite_rules,um,$(TESTS_DIR)/isa/rv64um))
else
$(foreach s,$(SUITES),$(eval $(s)_HEX := $$(wildcard $(SW)/$(s)/*.hex)))
endif

tests: $(foreach s,$(SUITES),$($(s)_HEX))

# Simulation

VERILATOR_FLAGS := --binary --timing --assert --trace-vcd --trace-structs -j 0 -Wno-fatal -Wno-lint \
                   --x-initial unique --x-assign unique -O3

$(BUILD)/verilator/simv: $(RTL) tb/tb_mem.sv tb/tb_core.sv
	@mkdir -p $(@D)
	$(VERILATOR) $(VERILATOR_FLAGS) --top-module tb_core --Mdir $(@D)/obj -o ../simv \
	  -F $(RTL_DIR)/files.f tb/tb_mem.sv tb/tb_core.sv > $(@D)/build.log 2>&1 \
	  || { cat $(@D)/build.log; exit 1; }

$(BUILD)/vcs/simv: $(RTL) tb/tb_mem.sv tb/tb_core.sv
	@mkdir -p $(@D)
	$(VCS) -full64 -sverilog -timescale=1ns/1ps -debug_access+all -assert svaext \
	  -F $(RTL_DIR)/files.f tb/tb_mem.sv tb/tb_core.sv -top tb_core \
	  -Mdir=$(@D)/csrc -o $@ -l $(@D)/build.log

RUN_TESTS = $(PYTHON) scripts/run_tests.py --sim $(BUILD)/$(SIM)/simv --out $(BUILD)/run/$(SIM) \
            --seed $(SEED) $(if $(filter 1,$(WAVES)),--wave wave.vcd) \
            $(if $(filter verilator,$(SIM)),--sim-arg=+verilator+rand+reset+2)

sim: $(BUILD)/$(SIM)/simv tests
	@$(RUN_TESTS) --stall $(STALL) $(or $(wildcard $(SW)/*/$(TEST).hex),$(error no test named '$(TEST)', use for example TEST=first))

regress: $(BUILD)/$(SIM)/simv tests
	@$(RUN_TESTS) --stall $(STALL) $(foreach s,$(SUITE),$($(s)_HEX))

# Verilator goes first because it explains a problem best. Yosys then reads the RTL as
# synthesis does, and finds the loops and declaration errors that Verilator accepts
# One module alone leaves some shared package constants unused, which is not a fault in it
lint: $(addprefix lint-,$(LINT_TOPS))

$(addprefix lint-,$(LINT_TOPS)): lint-%: $(RTL)
	@mkdir -p $(BUILD)
	@$(VERILATOR) --lint-only -Wall --quiet-stats $(if $(UNIT),-Wno-UNUSEDPARAM) --top-module $* rtl/lint.vlt \
	  $(LINT_SRC) || { echo "LINT: FAIL $*"; exit 1; }
	@$(YOSYS) -q -m slang -p "read_slang --top $* $(LINT_SRC); \
	  proc; opt_clean; select -assert-none t:\$$dlatch t:\$$adlatch; check -assert" \
	  > $(BUILD)/$@.log 2>&1 \
	  || { grep -vE '^ *\.\.\.$$' $(BUILD)/$@.log | head -20; \
	       echo "(full output in $(BUILD)/$@.log)"; \
	       ! grep -q 'found logic loop' $(BUILD)/$@.log || { \
	         echo "HINT: a signal depends on itself. The usual cause is a latch: some path through an"; \
	         echo "HINT: always_comb block leaves the signal, or some of its bits, without a value"; }; \
	       echo "LINT: FAIL $*"; exit 1; }
	@echo "LINT: PASS $*"

$(BUILD)/unit/%/simv: $(RTL) tb/unit/%_tb.sv
	@mkdir -p $(@D)
	@$(VERILATOR) $(VERILATOR_FLAGS) --top-module $*_tb --Mdir $(@D)/obj -o ../simv \
	  $(MODULE_SRC) tb/unit/$*_tb.sv > $(@D)/build.log 2>&1 \
	  || { cat $(@D)/build.log; exit 1; }

unit: $(foreach u,$(UNITS),$(BUILD)/unit/$(u)/simv)
	@status=0; for u in $(UNITS); do \
	  $(BUILD)/unit/$$u/simv | grep -v '^- ' | tee $(BUILD)/unit/$$u/result.log; \
	  grep -q '^UNIT: PASS' $(BUILD)/unit/$$u/result.log || status=1; \
	done; exit $$status

# Implementation

sta pnr:
	LIBRELANE_IMAGE=$(LIBRELANE_IMAGE) PDK_ROOT=$(PDK_ROOT) BUILD=$(BUILD) \
	  pnr/sky130/run.sh $@

syn:
	SAED32_LIB=$(SAED32_LIB) BUILD=$(BUILD) syn/run_syn.sh

# The server has no RISC-V tools, so the built tests travel with the sources
push: tests
	@test -n "$(REMOTE)" || { echo "set REMOTE in config.mk"; exit 2; }
	$(RSYNC) -a --exclude=.git --exclude=notes --exclude=config.mk --exclude=build \
	  --exclude=third_party $(PUSH_FLAGS) ./ $(REMOTE)/
	$(RSYNC) -a --exclude='*.elf' --exclude='*.bin' $(PUSH_FLAGS) $(SW) $(REMOTE)/build/

clean:
	rm -rf $(BUILD)/verilator $(BUILD)/vcs $(BUILD)/unit $(BUILD)/run $(BUILD)/sw
