// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Unit harness: cve2_cs_registers alone, with the parameters cve2_top passes to it for
// CV32E20 (PMPEnable=0, DbgTriggerEn=1, DbgHwBreakNum=1, RV32BNone, MHPMCounterNum=10,
// MHPMCounterWidth=40). Every input is free: any sequence of CSR accesses, traps, MRET/DRET,
// NMIs and debug entries. The only constraints are reset in the first cycle and the RTL's
// own interface contract (csr_op_en_i implies csr_access_i).

module fv_cs_registers_harness (
  input logic                 clk_i,
  input logic                 rst_ni,
  input logic [31:0]          hart_id,
  input logic                 mtvec_init,
  input logic [31:0]          boot_addr,
  input logic                 csr_access,
  input cve2_pkg::csr_num_e   csr_addr,
  input logic [31:0]          csr_wdata,
  input cve2_pkg::csr_op_e    csr_op,
  input logic                 csr_op_en,
  input logic                 irq_software,
  input logic                 irq_timer,
  input logic                 irq_external,
  input logic [15:0]          irq_fast,
  input logic                 nmi_mode,
  input logic                 debug_mode,
  input cve2_pkg::dbg_cause_e debug_cause,
  input logic                 debug_csr_save,
  input logic [31:0]          pc_if,
  input logic [31:0]          pc_id,
  input logic                 csr_save_if,
  input logic                 csr_save_id,
  input logic                 csr_restore_mret,
  input logic                 csr_restore_dret,
  input logic                 csr_save_cause,
  input cve2_pkg::exc_cause_e csr_mcause,
  input logic [31:0]          csr_mtval,
  input logic [10:0]          perf_ev
);
  import cve2_pkg::*;

  cve2_cs_registers #(
    .DbgTriggerEn     (1'b1),
    .DbgHwBreakNum    (1),
    .MHPMCounterNum   (10),
    .MHPMCounterWidth (40),
    .PMPEnable        (1'b0),
    .PMPGranularity   (0),
    .PMPNumRegions    (4),
    .RV32E            (1'b0),
    .RV32M            (RV32MFast),
    .RV32B            (RV32BNone)
  ) u_cs_registers (
    .clk_i                  (clk_i),
    .rst_ni                 (rst_ni),
    .hart_id_i              (hart_id),
    .priv_mode_id_o         (),
    .priv_mode_lsu_o        (),
    .csr_mstatus_tw_o       (),
    .csr_mtvec_o            (),
    .csr_mtvec_init_i       (mtvec_init),
    .boot_addr_i            (boot_addr),
    .csr_access_i           (csr_access),
    .csr_addr_i             (csr_addr),
    .csr_wdata_i            (csr_wdata),
    .csr_op_i               (csr_op),
    .csr_op_en_i            (csr_op_en),
    .csr_rdata_o            (),
    .irq_software_i         (irq_software),
    .irq_timer_i            (irq_timer),
    .irq_external_i         (irq_external),
    .irq_fast_i             (irq_fast),
    .nmi_mode_i             (nmi_mode),
    .irq_pending_o          (),
    .irqs_o                 (),
    .csr_mstatus_mie_o      (),
    .csr_mepc_o             (),
    .csr_pmp_cfg_o          (),
    .csr_pmp_addr_o         (),
    .csr_pmp_mseccfg_o      (),
    .debug_mode_i           (debug_mode),
    .debug_cause_i          (debug_cause),
    .debug_csr_save_i       (debug_csr_save),
    .csr_depc_o             (),
    .debug_single_step_o    (),
    .debug_ebreakm_o        (),
    .debug_ebreaku_o        (),
    .trigger_match_o        (),
    .pc_if_i                (pc_if),
    .pc_id_i                (pc_id),
    .csr_save_if_i          (csr_save_if),
    .csr_save_id_i          (csr_save_id),
    .csr_restore_mret_i     (csr_restore_mret),
    .csr_restore_dret_i     (csr_restore_dret),
    .csr_save_cause_i       (csr_save_cause),
    .csr_mcause_i           (csr_mcause),
    .csr_mtval_i            (csr_mtval),
    .illegal_csr_insn_o     (),
    .instr_ret_i            (perf_ev[0]),
    .instr_ret_compressed_i (perf_ev[1]),
    .iside_wait_i           (perf_ev[2]),
    .jump_i                 (perf_ev[3]),
    .branch_i               (perf_ev[4]),
    .branch_taken_i         (perf_ev[5]),
    .mem_load_i             (perf_ev[6]),
    .mem_store_i            (perf_ev[7]),
    .dside_wait_i           (perf_ev[8]),
    .wfi_wait_i             (perf_ev[9]),
    .div_wait_i             (perf_ev[10])
  );

  // Reset is asserted in the first cycle; after that it is unconstrained.
  logic init = 1'b1;
  always_ff @(posedge clk_i) init <= 1'b0;

  always_comb begin
    A_reset_first_cycle:  assume (!init || !rst_ni);
    A_op_en_needs_access: assume (!csr_op_en || csr_access);
  end

endmodule
