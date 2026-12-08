// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Formal checker for cve2_cs_registers, attached to every cve2_cs_registers instance by
// fv_binds.sv. Encodes the CV32E20 spec rulings:
//   - M-mode and Debug-mode only (no U-mode): misa.U == 0, mstatus.{TW,MPRV} == 0,
//     mstatus.MPP == M, dcsr.prv == M, and the ID and LSU privilege levels are always M.
//   - No PMP: pmpcfg0..3, pmpaddr0..15, mseccfg and mseccfgh are unimplemented and trap.
//   - menvcfg/menvcfgh and mcounteren do not exist without U-mode and trap.
//   - misa reads 0x4000_1104 (MXL=32, I, M, C; no B, no U).
//
// The *_q inputs are internal state, reached through the bind port list. Asserting them
// directly (and not only through a CSR read) is what makes the k-induction proof go through.

module fv_cve2_cs_registers_assert import cve2_pkg::*; (
  input logic        clk_i,
  input logic        rst_ni,
  // CSR access port
  input logic        csr_access_i,
  input logic [11:0] csr_addr_i,
  input logic [31:0] csr_wdata_i,
  input csr_op_e     csr_op_i,
  input logic        csr_op_en_i,
  input logic [31:0] csr_rdata_o,
  input logic        illegal_csr_insn_o,
  // Privilege outputs
  input priv_lvl_e   priv_mode_id_o,
  input priv_lvl_e   priv_mode_lsu_o,
  input logic        csr_mstatus_tw_o,
  // Events (for reachability covers only)
  input logic        debug_mode_i,
  input logic        debug_csr_save_i,
  input logic        csr_restore_mret_i,
  input logic        csr_restore_dret_i,
  input logic        csr_save_cause_i,
  input logic        nmi_mode_i,
  // Internal state
  input priv_lvl_e   priv_lvl_q,
  input logic        mstatus_tw_q,
  input logic        mstatus_mprv_q,
  input priv_lvl_e   mstatus_mpp_q,
  input priv_lvl_e   mstack_mpp_q,
  input priv_lvl_e   dcsr_prv_q
);

  localparam logic [31:0] MISA_CV32E20 = 32'h4000_1104;  // MXL=1 | M | I | C

  wire acc        = csr_access_i;
  wire is_misa    = (csr_addr_i == CSR_MISA);
  wire is_mstatus = (csr_addr_i == CSR_MSTATUS);
  wire is_dcsr    = (csr_addr_i == CSR_DCSR);
  wire is_pmpcfg  = (csr_addr_i inside {CSR_PMPCFG0, CSR_PMPCFG1, CSR_PMPCFG2, CSR_PMPCFG3});
  wire is_pmpaddr = (csr_addr_i inside {CSR_PMPADDR0,  CSR_PMPADDR1,  CSR_PMPADDR2,  CSR_PMPADDR3,
                                        CSR_PMPADDR4,  CSR_PMPADDR5,  CSR_PMPADDR6,  CSR_PMPADDR7,
                                        CSR_PMPADDR8,  CSR_PMPADDR9,  CSR_PMPADDR10, CSR_PMPADDR11,
                                        CSR_PMPADDR12, CSR_PMPADDR13, CSR_PMPADDR14, CSR_PMPADDR15});
  wire is_mseccfg = (csr_addr_i inside {CSR_MSECCFG, CSR_MSECCFGH});
  wire is_menvcfg = (csr_addr_i inside {CSR_MENVCFG, CSR_MENVCFGH});
  wire is_mcnten  = (csr_addr_i == CSR_MCOUNTEREN);
  wire wr_op      = csr_op_en_i && (csr_op_i inside {CSR_OP_WRITE, CSR_OP_SET, CSR_OP_CLEAR});

  always_comb begin
    // ---- misa: constant, no U, no B ----
    P_csr_misa_value:    assert (!is_misa || csr_rdata_o == MISA_CV32E20);
    P_csr_misa_U_zero:   assert (!is_misa || !csr_rdata_o[20]);
    P_csr_misa_B_zero:   assert (!is_misa || !csr_rdata_o[1]);

    // ---- mstatus: TW/MPRV hard-wired to 0, MPP hard-wired to M ----
    P_csr_mstatus_tw_q:   assert (!mstatus_tw_q);
    P_csr_mstatus_mprv_q: assert (!mstatus_mprv_q);
    P_csr_mstatus_mpp_q:  assert (mstatus_mpp_q == PRIV_LVL_M);
    P_csr_mstatus_tw_o:   assert (!csr_mstatus_tw_o);
    P_csr_mstatus_read:   assert (!is_mstatus ||
                                  (!csr_rdata_o[CSR_MSTATUS_TW_BIT] &&
                                   !csr_rdata_o[CSR_MSTATUS_MPRV_BIT] &&
                                   csr_rdata_o[CSR_MSTATUS_MPP_BIT_HIGH:CSR_MSTATUS_MPP_BIT_LOW] ==
                                   PRIV_LVL_M));
    // NMI stack copy of MPP (restored into mstatus.MPP on MRET from an NMI).
    P_csr_mstack_mpp_q:   assert (mstack_mpp_q == PRIV_LVL_M);

    // ---- privilege level: always M ----
    P_csr_priv_q:        assert (priv_lvl_q      == PRIV_LVL_M);
    P_csr_priv_id:       assert (priv_mode_id_o  == PRIV_LVL_M);
    P_csr_priv_lsu:      assert (priv_mode_lsu_o == PRIV_LVL_M);

    // ---- dcsr.prv: always M ----
    P_csr_dcsr_prv_q:    assert (dcsr_prv_q == PRIV_LVL_M);
    P_csr_dcsr_read:     assert (!is_dcsr || csr_rdata_o[1:0] == PRIV_LVL_M);

    // ---- unimplemented CSRs trap on any access (read, write, set, clear) ----
    P_csr_pmpcfg_trap:   assert (!(acc && is_pmpcfg)  || illegal_csr_insn_o);
    P_csr_pmpaddr_trap:  assert (!(acc && is_pmpaddr) || illegal_csr_insn_o);
    P_csr_mseccfg_trap:  assert (!(acc && is_mseccfg) || illegal_csr_insn_o);
    P_csr_menvcfg_trap:  assert (!(acc && is_menvcfg) || illegal_csr_insn_o);
    P_csr_mcnten_trap:   assert (!(acc && is_mcnten)  || illegal_csr_insn_o);

    // ---- reachability: each guarded scenario can actually happen ----
    C_csr_misa_read:      cover (rst_ni && acc && is_misa && !illegal_csr_insn_o);
    C_csr_mstatus_try_u:  cover (rst_ni && acc && wr_op && is_mstatus && !illegal_csr_insn_o &&
                                 csr_op_i == CSR_OP_WRITE &&
                                 csr_wdata_i[CSR_MSTATUS_TW_BIT] && csr_wdata_i[CSR_MSTATUS_MPRV_BIT] &&
                                 csr_wdata_i[CSR_MSTATUS_MPP_BIT_HIGH:CSR_MSTATUS_MPP_BIT_LOW] == 2'b00);
    C_csr_dcsr_try_u:     cover (rst_ni && acc && wr_op && is_dcsr && debug_mode_i &&
                                 !illegal_csr_insn_o && csr_op_i == CSR_OP_WRITE &&
                                 csr_wdata_i[1:0] == 2'b00);
    C_csr_mret:           cover (rst_ni && csr_restore_mret_i && !nmi_mode_i);
    C_csr_mret_nmi:       cover (rst_ni && csr_restore_mret_i &&  nmi_mode_i);
    C_csr_dret:           cover (rst_ni && csr_restore_dret_i);
    C_csr_debug_entry:    cover (rst_ni && debug_csr_save_i);
    C_csr_trap_entry:     cover (rst_ni && csr_save_cause_i);
    C_csr_pmpcfg_trap:    cover (rst_ni && acc && is_pmpcfg  && illegal_csr_insn_o);
    C_csr_pmpaddr_trap:   cover (rst_ni && acc && is_pmpaddr && illegal_csr_insn_o);
    C_csr_mseccfg_trap:   cover (rst_ni && acc && is_mseccfg && illegal_csr_insn_o);
    C_csr_menvcfg_trap:   cover (rst_ni && acc && is_menvcfg && illegal_csr_insn_o);
    C_csr_mcnten_trap:    cover (rst_ni && acc && is_mcnten  && illegal_csr_insn_o);
    // Sanity: an implemented M-mode CSR is still writable (not everything traps).
    C_csr_mscratch_write: cover (rst_ni && acc && wr_op && csr_addr_i == CSR_MSCRATCH &&
                                 !illegal_csr_insn_o);
  end

endmodule
