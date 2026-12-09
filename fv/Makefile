# Copyright (c) 2026 S. B. Mahafuj Bondhon
# SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
#
# Formal verification of CV32E20 (cve2) with SymbiYosys + smtbmc. See README.md.
#
#   make                          # every job in JOBS, then a PASS/FAIL summary
#   make fv_cve2_top_bmc          # one job: <harness>_<task>
#   make FRONTEND=sv2v            # sv2v + read_verilog instead of read_slang
#   make SOLVER=z3                # smtbmc solver (default yices)
#   make CV_CORE_PATH=<abs dir>   # use an existing cve2 checkout as is (absolute path)
#   make YOWASP=1                 # YoWASP yosys/smtbmc (implies SOLVER=z3 unless given)
#   make info | clean

FV_DIR     := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
CV32E20_DV ?= $(abspath $(FV_DIR)/..)

###############################################################################
# Core RTL. Same repo/branch/hash variables and the same clone-or-use-CV_CORE_PATH choice as
# the simulation flow (sim/ExternalRepos.mk, mk/Common.mk). mk/Common.mk itself is not
# included: it requires the RISC-V SW toolchain variables (CV_SW_*).
include $(CV32E20_DV)/sim/ExternalRepos.mk

CV_CORE_LC  := cv32e20
CV_CORE_PKG := $(CV32E20_DV)/core-v-cores/$(CV_CORE_LC)
# CV_CORE_PATH must be absolute: `make -C fv` would resolve a relative one against fv/, not
# against the directory make was started from.
ifneq ($(CV_CORE_PATH),)
  ifneq ($(patsubst /%,,$(CV_CORE_PATH)),)
    $(error CV_CORE_PATH must be an absolute path, not '$(CV_CORE_PATH)')
  endif
endif
CORE_DIR    := $(if $(CV_CORE_PATH),$(abspath $(CV_CORE_PATH)),$(CV_CORE_PKG))

# The clone is made in the (git-ignored) build directory and moved into place only after the
# pinned commit is checked out, so an interrupted or failed clone never leaves a half-made
# core-v-cores/cv32e20 behind.
CORE_CLONE := $(FV_DIR)/build/core-clone.tmp
ifeq ($(CV_CORE_BRANCH),master)
  CLONE_CV_CORE_CMD = git clone $(CV_CORE_REPO) $(CORE_CLONE)
else
  CLONE_CV_CORE_CMD = git clone -b $(CV_CORE_BRANCH) --single-branch $(CV_CORE_REPO) $(CORE_CLONE)
endif
ifneq ($(CV_CORE_HASH),head)
  CLONE_CV_CORE_CMD += && git -C $(CORE_CLONE) checkout -q $(CV_CORE_HASH)
endif

RTL_DIR   := $(CORE_DIR)/rtl
PRIM_DIR  := $(CORE_DIR)/vendor/lowrisc_ip/ip/prim/rtl
INC_DIRS  := $(RTL_DIR) $(PRIM_DIR) $(CORE_DIR)/vendor/lowrisc_ip/dv/sv/dv_utils
# rtl/cve2_clock_gate.sv is replaced by sv/fv_cve2_clock_gate.sv (see that file).
CORE_SRCS := $(PRIM_DIR)/prim_ram_1p_pkg.sv \
             $(addprefix $(RTL_DIR)/, \
               cve2_pkg.sv cve2_alu.sv cve2_compressed_decoder.sv cve2_controller.sv \
               cve2_csr.sv cve2_counter.sv cve2_cs_registers.sv cve2_decoder.sv \
               cve2_ex_block.sv cve2_fetch_fifo.sv cve2_id_stage.sv cve2_if_stage.sv \
               cve2_load_store_unit.sv cve2_multdiv_fast.sv cve2_multdiv_slow.sv \
               cve2_prefetch_buffer.sv cve2_register_file_ff.sv cve2_wb.sv cve2_core.sv \
               cve2_top.sv)
# Headers `included by the sources (prim_assert.sv, *.svh); only used for sv2v rebuild checks.
CORE_HDRS  = $(wildcard $(PRIM_DIR)/prim_assert*.sv $(addsuffix /*.svh,$(INC_DIRS)))

###############################################################################
# Formal sources and jobs
FV_SV     := $(FV_DIR)/sv
FV_SRCS   := $(FV_SV)/fv_cve2_decoder_assert.sv $(FV_SV)/fv_cve2_cs_registers_assert.sv \
             $(FV_SV)/fv_cve2_clock_gate.sv
BINDS_SRC := $(FV_SV)/fv_binds.sv
HARNESSES := fv_decoder fv_cs_registers fv_cve2_top
# The [tasks] of each fv_<harness>.sby; a job is <harness>_<task>.
TASKS_fv_decoder      := bmc prove cover
TASKS_fv_cs_registers := bmc prove cover
TASKS_fv_cve2_top     := bmc cover
ALL_JOBS  := $(foreach h,$(HARNESSES),$(addprefix $(h)_,$(TASKS_$(h))))
JOBS      ?= $(ALL_JOBS)

ifeq ($(strip $(JOBS)),)
  $(error JOBS is empty; give one or more of: $(ALL_JOBS))
endif
ifneq ($(filter-out $(ALL_JOBS),$(JOBS)),)
  $(error unknown job(s) in JOBS: $(filter-out $(ALL_JOBS),$(JOBS)); known: $(ALL_JOBS))
endif

# Extra preprocessor defines (DEFINES="FOO BAR" -> -DFOO -DBAR). SYNTHESIS selects
# prim_assert's dummy macros, so the RTL's own embedded assertions are not part of this check
# (read_slang predefines SYNTHESIS anyway; sv2v needs it given explicitly).
DEFINES ?=
DEFS    := -DSYNTHESIS $(addprefix -D,$(DEFINES))

###############################################################################
# Tools
FRONTEND  ?= slang
SBY       ?= sby
SV2V      ?= sv2v
PYTHON    ?= python3
# read_slang -j 1: single-threaded elaboration. Needed by YoWASP (no threads), harmless natively.
SLANG_J   ?= -j 1
SBY_FLAGS ?=
ifeq ($(YOWASP),1)
  SBY_FLAGS += --yosys yowasp-yosys --smtbmc yowasp-yosys-smtbmc
  SOLVER    ?= z3
endif
SOLVER    ?= yices

ifeq ($(filter $(FRONTEND),slang sv2v),)
  $(error FRONTEND must be slang or sv2v, not '$(FRONTEND)')
endif

BUILD := $(FV_DIR)/build

# ---- Frontends: the read script each sby job starts from ------------------------------------
READ_slang = read_slang $(SLANG_J) $(DEFS) $(addprefix -I,$(INC_DIRS)) --top $(1)_harness \
             $(CORE_SRCS) $(FV_SRCS) $(BINDS_SRC) $(FV_SV)/$(1)_harness.sv
READ_sv2v  = read_verilog -formal $(BUILD)/$(1).v
READ_DEPS_slang =
READ_DEPS_sv2v  = $(BUILD)/$(1).v

###############################################################################
.PHONY: all core info clean FORCE $(ALL_JOBS)
.DEFAULT_GOAL := all

# Every job runs (sub-make -k) even if one fails; then the summary, and a non-zero exit unless
# every job has a fresh PASS status. Old statuses are removed first, so a job whose prerequisite
# fails (core checkout, sv2v) shows MISSING instead of an earlier PASS. A single job target
# (make fv_decoder_bmc) exits with sby's own exit code.
all:
	@rm -f $(foreach j,$(JOBS),$(BUILD)/$(j)/status $(BUILD)/$(j).time)
	@$(MAKE) --no-print-directory -k $(JOBS); true
	@echo "==== fv summary (FRONTEND=$(FRONTEND) SOLVER=$(SOLVER), core: $(CORE_DIR)) ===="
	@for j in $(JOBS); do \
	  printf '  %-24s %-8s %5s s\n' $$j "$$(awk '{print $$1}' $(BUILD)/$$j/status 2>/dev/null || echo MISSING)" \
	    "$$(cat $(BUILD)/$$j.time 2>/dev/null || echo ?)"; \
	done
	@for j in $(JOBS); do grep -q '^PASS' $(BUILD)/$$j/status 2>/dev/null || exit 1; done

# core: the checkout exists and, unless CV_CORE_PATH is given, is at the pinned CV_CORE_HASH. An
# existing checkout is never changed: on a mismatch the build stops and says how to fix it.
core: $(RTL_DIR)/cve2_top.sv
ifeq ($(CV_CORE_PATH),)
ifneq ($(CV_CORE_HASH),head)
	@have=$$(git -C $(CV_CORE_PKG) rev-parse -q --verify HEAD 2>/dev/null); \
	want=$$(git -C $(CV_CORE_PKG) rev-parse -q --verify '$(CV_CORE_HASH)^{commit}' 2>/dev/null); \
	if [ -z "$$have" ] || [ "$$have" != "$$want" ]; then \
	  echo "error: $(CV_CORE_PKG) is at $${have:-<not a git checkout>}," >&2; \
	  echo "       not at CV_CORE_HASH=$(CV_CORE_HASH) pinned in sim/ExternalRepos.mk." >&2; \
	  echo "       Check out the pin there, remove the directory to re-clone it, or pass" >&2; \
	  echo "       CV_CORE_PATH=<absolute path> to use a checkout as is." >&2; \
	  exit 1; \
	fi
endif
endif

# The other core sources exist only once `core` has cloned the checkout (rtl/cve2_top.sv is the
# clone's own target). Ordering them after `core` keeps `make -j` on a fresh checkout from
# looking for rules to make them.
$(filter-out $(RTL_DIR)/cve2_top.sv,$(CORE_SRCS)): | core

$(RTL_DIR)/cve2_top.sv:
ifneq ($(CV_CORE_PATH),)
	$(error CV_CORE_PATH=$(CV_CORE_PATH) does not contain rtl/cve2_top.sv)
endif
	@if [ -e $(CV_CORE_PKG) ]; then \
	  echo "error: $(CV_CORE_PKG) exists but has no rtl/cve2_top.sv; remove it to re-clone." >&2; \
	  exit 1; \
	fi
	rm -rf $(CORE_CLONE)
	mkdir -p $(dir $(CORE_CLONE)) $(dir $(CV_CORE_PKG))
	$(CLONE_CV_CORE_CMD)
	mv $(CORE_CLONE) $(CV_CORE_PKG)

# info: which checkout is used, against the pin (no pin check, so it also works on a mismatch).
info: $(RTL_DIR)/cve2_top.sv
	@echo "core dir : $(CORE_DIR)"
	@echo "core HEAD: $$(git -C $(CORE_DIR) log -1 --format='%h %s' 2>/dev/null || echo 'not a git checkout')"
	@echo "pinned   : $(CV_CORE_REPO) $(CV_CORE_BRANCH) $(CV_CORE_HASH)"

$(BUILD):
	mkdir -p $@

# Generated files are rewritten only when their content changes, so a change of FRONTEND,
# SOLVER, DEFINES or CV_CORE_PATH reruns the jobs that depend on them.
UPDATE = cmp -s $@.tmp $@ && rm -f $@.tmp || mv $@.tmp $@

$(BUILD)/read_%.ys: FORCE | $(BUILD)
	@echo '$(call READ_$(FRONTEND),$*)' > $@.tmp; $(UPDATE)

# The job's .sby: the committed one with the engine line set to SOLVER. sby resolves its
# [files] paths (build/read_*.ys) from the current directory, so jobs run from FV_DIR.
$(BUILD)/%.sby: $(FV_DIR)/%.sby FORCE | $(BUILD)
	@sed -E 's/^smtbmc +[a-z0-9]+/smtbmc $(SOLVER)/' $< > $@.tmp; $(UPDATE)

# sv2v configuration stamp: rewritten (and so newer than every build/*.v) whenever the defines,
# the core checkout or the sv2v binary change, even if the new checkout's files are older.
SV2V_CFG := $(BUILD)/.sv2v_cfg.stamp
$(SV2V_CFG): FORCE | $(BUILD)
	@printf '%s\n' 'DEFS=$(DEFS)' 'CV_CORE_PATH=$(CV_CORE_PATH)' 'CORE_DIR=$(CORE_DIR)' \
	  'RTL_DIR=$(RTL_DIR)' 'PRIM_DIR=$(PRIM_DIR)' 'INC_DIRS=$(INC_DIRS)' \
	  "SV2V=$(SV2V) $$($(SV2V) --version 2>/dev/null)" > $@.tmp; $(UPDATE)

# sv2v cannot parse bind: apply fv_binds.sv to build-dir copies of the bind targets first.
$(BUILD)/%.v: $(SV2V_CFG) $(CORE_SRCS) $(CORE_HDRS) $(FV_SRCS) $(BINDS_SRC) $(FV_SV)/%_harness.sv \
              $(FV_DIR)/scripts/sv2v_expand_binds.py
	@echo "---- sv2v $*_harness ----"
	@srcs="$$($(PYTHON) $(FV_DIR)/scripts/sv2v_expand_binds.py $(BINDS_SRC) $(BUILD)/$*_rtl $(CORE_SRCS))" && \
	$(SV2V) $(DEFS) -E Assert $(addprefix -I,$(INC_DIRS)) --top $*_harness \
	  $$srcs $(FV_SRCS) $(FV_SV)/$*_harness.sv -w $(BUILD)/$*.tmp.v && mv $(BUILD)/$*.tmp.v $@

# <harness>_<task>: run one sby task; status in build/<job>/status, log in build/<job>.log.
# The old status is removed first, so a run that never starts cannot leave a stale PASS. The
# recipe fails with sby's exit code, or with 1 if sby exits 0 without writing PASS.
define job_rule
$(1)_$(2): core $(BUILD)/$(1).sby $(BUILD)/read_$(1).ys $(call READ_DEPS_$(FRONTEND),$(1))
	@echo "---- $(1)_$(2) ($(FRONTEND), $(SOLVER)) ----"
	@rm -f $(BUILD)/$(1)_$(2)/status $(BUILD)/$(1)_$(2).time; start=$$$$(date +%s); \
	(cd $(FV_DIR) && $(SBY) $(SBY_FLAGS) -f -d $(BUILD)/$(1)_$(2) $(BUILD)/$(1).sby $(2)) > $(BUILD)/$(1)_$(2).log 2>&1; \
	rc=$$$$?; \
	if [ $$$$rc -eq 0 ] && ! grep -q '^PASS' $(BUILD)/$(1)_$(2)/status 2>/dev/null; then rc=1; fi; \
	echo $$$$(( $$$$(date +%s) - start )) > $(BUILD)/$(1)_$(2).time; \
	grep -E 'Assert failed|Unreached cover|summary: (engine|successful)|DONE|ERROR' $(BUILD)/$(1)_$(2).log \
	  | sed 's/^SBY .*\] //' | tail -n 8; \
	echo "     wall time: $$$$(cat $(BUILD)/$(1)_$(2).time) s, exit $$$$rc"; \
	exit $$$$rc
endef
$(foreach h,$(HARNESSES),$(foreach t,$(TASKS_$(h)),$(eval $(call job_rule,$(h),$(t)))))

FORCE:

clean:
	rm -rf $(BUILD)
