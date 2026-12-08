// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Attaches the formal checkers to the unmodified cve2 RTL. A bind targets the module, so the
// same checkers run inside fv_cve2_top_harness (full core) and inside the unit harnesses.

bind cve2_decoder fv_cve2_decoder_assert #(
  .RV32B (RV32B)
) u_fv_decoder_assert (
  .clk_i            (clk_i),
  .rst_ni           (rst_ni),
  .instr_rdata_i    (instr_rdata_i),
  .illegal_c_insn_i (illegal_c_insn_i),
  .illegal_insn_o   (illegal_insn_o)
);

bind cve2_cs_registers fv_cve2_cs_registers_assert u_fv_cs_registers_assert (
  .clk_i              (clk_i),
  .rst_ni             (rst_ni),
  .csr_access_i       (csr_access_i),
  .csr_addr_i         (csr_addr_i),
  .csr_wdata_i        (csr_wdata_i),
  .csr_op_i           (csr_op_i),
  .csr_op_en_i        (csr_op_en_i),
  .csr_rdata_o        (csr_rdata_o),
  .illegal_csr_insn_o (illegal_csr_insn_o),
  .priv_mode_id_o     (priv_mode_id_o),
  .priv_mode_lsu_o    (priv_mode_lsu_o),
  .csr_mstatus_tw_o   (csr_mstatus_tw_o),
  .debug_mode_i       (debug_mode_i),
  .debug_csr_save_i   (debug_csr_save_i),
  .csr_restore_mret_i (csr_restore_mret_i),
  .csr_restore_dret_i (csr_restore_dret_i),
  .csr_save_cause_i   (csr_save_cause_i),
  .nmi_mode_i         (nmi_mode_i),
  .priv_lvl_q         (priv_lvl_q),
  .mstatus_tw_q       (mstatus_q.tw),
  .mstatus_mprv_q     (mstatus_q.mprv),
  .mstatus_mpp_q      (mstatus_q.mpp),
  .mstack_mpp_q       (mstack_q.mpp),
  .dcsr_prv_q         (dcsr_q.prv)
);
