#!/usr/bin/env bash
# Copyright (c) 2026 S. B. Mahafuj Bondhon
# SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
#
# Non-vacuity check for the fv checkers.
#
# Copies the cve2 rtl/ directory and fv/ into a fresh temporary directory; the real checkout
# is only read. Each mutant makes ONE targeted edit to a guarded RTL condition and runs the
# matching unit-harness BMC. It must FAIL, and at least one failing assertion must be one of
# the properties that guard that condition. Unmutated controls (M0) must PASS, which shows a
# mutant's failure comes from the mutation and not from the copy/build plumbing.
#
# Usage:  fv/scripts/mutate_check.sh
# Env:    CV_CORE_PATH  cve2 checkout to copy (default: core-v-cores/cv32e20, cloned if absent)
#         FRONTEND      slang (default) or sv2v
#         YOWASP=1      use YoWASP yosys/smtbmc (passed through to make)
#         DEPTH         BMC depth for the mutant runs (default 6; every mutant fails by step 4)
#         KEEP=1        keep the temporary directory
set -uo pipefail

FV="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$FV/.." && pwd)"
if [ -z "${CV_CORE_PATH:-}" ]; then
  make -s -C "$FV" core >/dev/null || { echo "core checkout missing or not at the pin (see above)"; exit 2; }
  CORE="$REPO/core-v-cores/cv32e20"
else
  CORE="$(cd "$CV_CORE_PATH" && pwd)"
fi
DEPTH="${DEPTH:-6}"
MAKE_ARGS=(FRONTEND="${FRONTEND:-slang}" CV32E20_DV="$REPO")
[ -n "${YOWASP:-}" ] && MAKE_ARGS+=(YOWASP="$YOWASP")

TMP="${TMPDIR:-/tmp}"
WORK="$(mktemp -d "${TMP%/}/fv_cve2_mutants.XXXXXX")"
cleanup() { if [ "${KEEP:-0}" = 1 ]; then echo "kept: $WORK"; else rm -rf "$WORK"; fi; }
trap cleanup EXIT

# id | rtl file | exact original text (must occur once; \n allowed; no '|') | replacement | harness |
# properties that guard the mutated condition (the counterexample must violate one of them)
MUTANTS=(
"M0|-|-|-|fv_decoder|-"
"M0|-|-|-|fv_cs_registers|-"
"M1|cve2_decoder.sv|{7'b010_0100, 3'b111}: illegal_insn = (RV32B != RV32BNone) ? 1'b0 : 1'b1; // bfp|{7'b010_0100, 3'b111}: illegal_insn = 1'b0; // bfp|fv_decoder|P_dec_sh1add_illegal P_dec_andn_illegal P_dec_zba_illegal P_dec_zbb_illegal P_dec_zbs_illegal"
"M2|cve2_decoder.sv|5'b0_1101: illegal_insn = (RV32B != RV32BNone) ? 1'b0 : 1'b1;           // binvi|5'b0_1101: illegal_insn = 1'b0; // binvi|fv_decoder|P_dec_bseti_illegal P_dec_zbs_illegal"
"M3|cve2_decoder.sv|7'b000_0101: illegal_insn = (RV32B != RV32BNone) ? 1'b0 : 1'b1;      // sext.h|7'b000_0101: illegal_insn = 1'b0; // sext.h|fv_decoder|P_dec_clz_illegal P_dec_zbb_illegal"
"M4|cve2_decoder.sv|5'b0_1001: illegal_insn = (RV32B != RV32BNone) ? 1'b0 : 1'b1;          // bexti|5'b0_1001: illegal_insn = 1'b0; // bexti|fv_decoder|P_dec_zbb_illegal P_dec_zbs_illegal"
"M5|cve2_decoder.sv|{7'b010_0000, 3'b101}: illegal_insn = 1'b0;|{7'b010_0000, 3'b101}: illegal_insn = 1'b1;|fv_decoder|P_dec_add_legal"
"M6|cve2_cs_registers.sv|localparam int unsigned UmodeEnabled = 0;|localparam int unsigned UmodeEnabled = 1;|fv_cs_registers|P_csr_misa_value P_csr_misa_U_zero P_csr_mstack_mpp_q P_csr_menvcfg_trap P_csr_mcnten_trap"
"M7|cve2_cs_registers.sv|(RV32BEnabled      <<  1)  // B|(1                 <<  1)  // B|fv_cs_registers|P_csr_misa_value P_csr_misa_B_zero"
"M8|cve2_cs_registers.sv|tw:   csr_wdata_int[CSR_MSTATUS_TW_BIT] & umode_control|tw:   csr_wdata_int[CSR_MSTATUS_TW_BIT]|fv_cs_registers|P_csr_mstatus_tw_q P_csr_mstatus_tw_o P_csr_mstatus_read"
"M9|cve2_cs_registers.sv|mprv: csr_wdata_int[CSR_MSTATUS_MPRV_BIT] & umode_control,|mprv: csr_wdata_int[CSR_MSTATUS_MPRV_BIT],|fv_cs_registers|P_csr_mstatus_mprv_q P_csr_mstatus_read"
"M10|cve2_cs_registers.sv|mstatus_d.mpp  = umode_control ? PRIV_LVL_U : PRIV_LVL_M;|mstatus_d.mpp  = PRIV_LVL_U;|fv_cs_registers|P_csr_mstatus_mpp_q P_csr_mstatus_read"
"M11|cve2_cs_registers.sv|mstack_d.mpp   = mstatus_q.mpp;|mstack_d.mpp   = PRIV_LVL_U;|fv_cs_registers|P_csr_mstack_mpp_q"
"M12|cve2_cs_registers.sv|!(umode_control && (dcsr_d.prv == PRIV_LVL_U))) begin|!(dcsr_d.prv == PRIV_LVL_U)) begin|fv_cs_registers|P_csr_dcsr_prv_q P_csr_dcsr_read"
"M13|cve2_cs_registers.sv|priv_lvl_d = dcsr_q.prv;|priv_lvl_d = PRIV_LVL_U;|fv_cs_registers|P_csr_priv_q P_csr_priv_id P_csr_priv_lsu"
"M14|cve2_cs_registers.sv|CSR_PMPCFG0,   CSR_PMPCFG1,   CSR_PMPCFG2,   CSR_PMPCFG3,|CSR_PMPCFG0,   CSR_PMPCFG1,   CSR_PMPCFG2,|fv_cs_registers|P_csr_pmpcfg_trap"
"M15|cve2_cs_registers.sv|CSR_PMPADDR12, CSR_PMPADDR13, CSR_PMPADDR14, CSR_PMPADDR15}) begin|CSR_PMPADDR12, CSR_PMPADDR13, CSR_PMPADDR14}) begin|fv_cs_registers|P_csr_pmpaddr_trap"
"M16|cve2_cs_registers.sv|CSR_MSECCFGH: begin\n        if (PMPEnable) begin|CSR_MSECCFGH: begin\n        if (1'b1) begin|fv_cs_registers|P_csr_mseccfg_trap"
"M17|cve2_cs_registers.sv|CSR_MENVCFG, CSR_MENVCFGH: begin\n        if (umode_control) begin|CSR_MENVCFG, CSR_MENVCFGH: begin\n        if (1'b1) begin|fv_cs_registers|P_csr_menvcfg_trap"
"M18|cve2_cs_registers.sv|CSR_MCOUNTEREN: begin\n        if (umode_control) begin|CSR_MCOUNTEREN: begin\n        if (1'b1) begin|fv_cs_registers|P_csr_mcnten_trap"
)

# Apply one textual mutation; fail unless the original text occurs exactly once.
mutate() {
  python3 -I - "$@" <<'PY'
import codecs, sys
path, old, new = sys.argv[1], *(codecs.decode(s, "unicode_escape") for s in sys.argv[2:4])
text = open(path).read()
if text.count(old) != 1:
    sys.exit("expected exactly one occurrence of %r in %s, found %d" % (old, path, text.count(old)))
open(path, "w").write(text.replace(old, new))
PY
}

# Property labels of the failing assertions. smtbmc reports "Assert failed in <top>: <what>", where
# <what> is the hierarchical label (...P_foo) or a <file>:<line> location; for a location the
# label is the nearest P_* name at or above that line.
failed_labels() {
  grep -hE "Assert failed in " "$1" | sed -E 's/.*Assert failed in [^:]+: //' | sort -u |
  while read -r what _; do
    if [[ $what =~ (^|\.)(P_[A-Za-z0-9_]+)$ ]]; then
      echo "${BASH_REMATCH[2]}"
    elif [[ $what =~ ^([^:]+):([0-9]+) ]]; then
      f="${BASH_REMATCH[1]}"; [ -f "$f" ] || f="$2/$f"
      awk -v n="${BASH_REMATCH[2]}" 'NR<=n && match($0, /P_[A-Za-z0-9_]+/) { lab = substr($0, RSTART, RLENGTH) }
                                     NR==n { print lab; exit }' "$f"
    fi
  done | sort -u | tr '\n' ' ' | sed 's/ $//'
}

overall=0
printf '%-4s %-16s %-24s %-15s %5s  %s\n' ID HARNESS MUTATED RESULT TIME FAILING_PROPERTIES
for m in "${MUTANTS[@]}"; do
  IFS='|' read -r id file old new harness expect <<<"$m"
  mdir="$WORK/${id}_${harness}"
  mkdir -p "$mdir/core" "$mdir/fv"
  cp -R "$CORE/rtl" "$mdir/core/rtl"
  # Real copies, not symlinks: YoWASP's WASI sandbox does not follow links out of the tree.
  for d in ip/prim/rtl dv/sv/dv_utils; do
    mkdir -p "$mdir/core/vendor/lowrisc_ip/$d"
    cp -R "$CORE/vendor/lowrisc_ip/$d/." "$mdir/core/vendor/lowrisc_ip/$d"
  done
  cp -R "$FV/Makefile" "$FV"/*.sby "$FV/sv" "$FV/scripts" "$mdir/fv/"
  sed -i.orig -E "s/^bmc:( +)depth [0-9]+/bmc:\1depth $DEPTH/" "$mdir/fv/$harness.sby"

  what="(control)"
  if [ "$id" != M0 ]; then
    what="$file"
    mutate "$mdir/core/rtl/$file" "$old" "$new" || { echo "$id: mutation not applied"; overall=1; continue; }
  fi

  t0=$(date +%s)
  make -s -C "$mdir/fv" "${MAKE_ARGS[@]}" CV_CORE_PATH="$mdir/core" JOBS="${harness}_bmc" >"$mdir/make.log" 2>&1
  t1=$(date +%s)
  status=$(awk '{print $1}' "$mdir/fv/build/${harness}_bmc/status" 2>/dev/null || echo MISSING)
  labels=$(failed_labels "$mdir/fv/build/${harness}_bmc.log" "$mdir/fv/build/${harness}_bmc/src")

  if [ "$id" = M0 ]; then
    [ "$status" = PASS ] && verdict=OK || verdict=BAD
  else
    hit=0
    for e in $expect; do case " $labels " in *" $e "*) hit=1 ;; esac; done
    [ "$status" = FAIL ] && [ $hit = 1 ] && verdict=KILLED || verdict=SURVIVED
  fi
  case $verdict in OK|KILLED) ;; *) overall=1 ;; esac
  printf '%-4s %-16s %-24s %-15s %4ss  %s\n' "$id" "$harness" "$what" "$status/$verdict" "$((t1 - t0))" "${labels:--}"
done

echo
if [ $overall = 0 ]; then
  echo "RESULT: controls PASS and every mutant FAILS on an expected property (non-vacuous)."
else
  echo "RESULT: a control failed or a mutant survived; see above (KEEP=1 keeps $WORK)."
fi
exit $overall
