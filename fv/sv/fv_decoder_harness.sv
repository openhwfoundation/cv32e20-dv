// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Unit harness: cve2_decoder alone, with the CV32E20 parameters that cve2_top passes to it
// (RV32E=0, RV32M=RV32MFast, RV32B=RV32BNone, XInterface=0). Every input is free, so the
// checker bound by fv_binds.sv sees every possible 32-bit instruction word.

module fv_decoder_harness (
  input logic                    clk_i,
  input logic                    rst_ni,
  input logic [31:0]             instr,
  input logic                    instr_first_cycle,
  input logic                    illegal_c_insn,
  input cve2_pkg::readregflags_t x_rr
);
  import cve2_pkg::*;

  cve2_decoder #(
    .RV32E      (1'b0),
    .RV32M      (RV32MFast),
    .RV32B      (RV32BNone),
    .XInterface (1'b0)
  ) u_decoder (
    .clk_i                        (clk_i),
    .rst_ni                       (rst_ni),
    .illegal_insn_o               (),
    .ebrk_insn_o                  (),
    .mret_insn_o                  (),
    .dret_insn_o                  (),
    .ecall_insn_o                 (),
    .wfi_insn_o                   (),
    .jump_set_o                   (),
    .instr_first_cycle_i          (instr_first_cycle),
    .instr_rdata_i                (instr),
    .instr_rdata_alu_i            (instr),
    .illegal_c_insn_i             (illegal_c_insn),
    .imm_a_mux_sel_o              (),
    .imm_b_mux_sel_o              (),
    .imm_i_type_o                 (),
    .imm_s_type_o                 (),
    .imm_b_type_o                 (),
    .imm_u_type_o                 (),
    .imm_j_type_o                 (),
    .zimm_rs1_type_o              (),
    .rf_wdata_sel_o               (),
    .rf_we_o                      (),
    .rf_raddr_a_o                 (),
    .rf_raddr_b_o                 (),
    .rf_raddr_c_o                 (),
    .rf_waddr_o                   (),
    .rf_ren_a_o                   (),
    .rf_ren_b_o                   (),
    .rf_ren_c_o                   (),
    .alu_operator_o               (),
    .alu_op_a_mux_sel_o           (),
    .alu_op_b_mux_sel_o           (),
    .alu_multicycle_o             (),
    .mult_en_o                    (),
    .div_en_o                     (),
    .mult_sel_o                   (),
    .div_sel_o                    (),
    .multdiv_operator_o           (),
    .multdiv_signed_mode_o        (),
    .csr_access_o                 (),
    .csr_op_o                     (),
    .data_req_o                   (),
    .data_we_o                    (),
    .data_type_o                  (),
    .data_sign_extension_o        (),
    .x_issue_resp_register_read_i (x_rr),
    .jump_in_dec_o                (),
    .branch_in_dec_o              ()
  );

endmodule
