// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Formal checker for cve2_decoder, attached to every cve2_decoder instance by fv_binds.sv.
//
// With RV32B == RV32BNone (fixed by the cve2_top localparam for CV32E20), every Zba, Zbb and
// Zbs encoding decodes as illegal, for every rd/rs1/rs2/shamt. Baseline RV32I `add` decodes as
// legal. The checks are immediate assertions over the decoder's own ports, so they hold in the
// same way whether the decoder sits in fv_decoder_harness (free instruction word) or deep
// inside cve2_top (instruction word from the fetch path).

module fv_cve2_decoder_assert import cve2_pkg::*; #(
  parameter rv32b_e RV32B = RV32BNone
) (
  input logic        clk_i,
  input logic        rst_ni,
  input logic [31:0] instr_rdata_i,
  input logic        illegal_c_insn_i,
  input logic        illegal_insn_o
);

  wire [31:0] i   = instr_rdata_i;
  wire [6:0]  opc = i[6:0];
  wire [2:0]  f3  = i[14:12];
  wire [6:0]  f7  = i[31:25];
  wire [11:0] imm = i[31:20];

  wire op     = (opc == OPCODE_OP);
  wire op_imm = (opc == OPCODE_OP_IMM);

  // RISC-V Bitmanip 1.0.0, RV32 encodings. rd/rs1/rs2 (and shamt for *-i forms) are free.
  // Zba
  wire sh1add = op && f7 == 7'b0010000 && f3 == 3'b010;
  wire sh2add = op && f7 == 7'b0010000 && f3 == 3'b100;
  wire sh3add = op && f7 == 7'b0010000 && f3 == 3'b110;
  wire zba    = sh1add || sh2add || sh3add;
  // Zbb (register-register)
  wire andn   = op && f7 == 7'b0100000 && f3 == 3'b111;
  wire orn    = op && f7 == 7'b0100000 && f3 == 3'b110;
  wire xnor_  = op && f7 == 7'b0100000 && f3 == 3'b100;
  wire min_   = op && f7 == 7'b0000101 && f3 == 3'b100;
  wire minu   = op && f7 == 7'b0000101 && f3 == 3'b101;
  wire max_   = op && f7 == 7'b0000101 && f3 == 3'b110;
  wire maxu   = op && f7 == 7'b0000101 && f3 == 3'b111;
  wire rol    = op && f7 == 7'b0110000 && f3 == 3'b001;
  wire ror    = op && f7 == 7'b0110000 && f3 == 3'b101;
  wire zext_h = op && f7 == 7'b0000100 && f3 == 3'b100 && i[24:20] == 5'd0;
  // Zbb (unary / immediate)
  wire clz    = op_imm && f3 == 3'b001 && imm == 12'h600;
  wire ctz    = op_imm && f3 == 3'b001 && imm == 12'h601;
  wire cpop   = op_imm && f3 == 3'b001 && imm == 12'h602;
  wire sext_b = op_imm && f3 == 3'b001 && imm == 12'h604;
  wire sext_h = op_imm && f3 == 3'b001 && imm == 12'h605;
  wire rori   = op_imm && f3 == 3'b101 && f7 == 7'b0110000;
  wire orc_b  = op_imm && f3 == 3'b101 && imm == 12'h287;
  wire rev8   = op_imm && f3 == 3'b101 && imm == 12'h698;
  wire zbb    = andn || orn || xnor_ || min_ || minu || max_ || maxu || rol || ror || zext_h ||
                clz || ctz || cpop || sext_b || sext_h || rori || orc_b || rev8;
  // Zbs
  wire bclr   = op     && f7 == 7'b0100100 && f3 == 3'b001;
  wire bext   = op     && f7 == 7'b0100100 && f3 == 3'b101;
  wire binv   = op     && f7 == 7'b0110100 && f3 == 3'b001;
  wire bset   = op     && f7 == 7'b0010100 && f3 == 3'b001;
  wire bclri  = op_imm && f7 == 7'b0100100 && f3 == 3'b001;
  wire bexti  = op_imm && f7 == 7'b0100100 && f3 == 3'b101;
  wire binvi  = op_imm && f7 == 7'b0110100 && f3 == 3'b001;
  wire bseti  = op_imm && f7 == 7'b0010100 && f3 == 3'b001;
  wire zbs    = bclr || bext || binv || bset || bclri || bexti || binvi || bseti;
  // RV32I baseline
  wire add    = op && f7 == 7'b0000000 && f3 == 3'b000;

  // Configuration guard, outside the generate below: if this checker is ever bound to a decoder
  // built with bit-manipulation enabled, the run fails here instead of silently dropping every
  // check in g_rv32b_none.
  always_comb begin
    P_dec_rv32b_none: assert (RV32B == RV32BNone);
  end

  if (RV32B == RV32BNone) begin : g_rv32b_none
    always_comb begin
      // Named representatives (one label per instruction called out in the CV32E20 spec ruling).
      P_dec_sh1add_illegal: assert (!sh1add || illegal_insn_o);
      P_dec_andn_illegal:   assert (!andn   || illegal_insn_o);
      P_dec_clz_illegal:    assert (!clz    || illegal_insn_o);
      P_dec_bseti_illegal:  assert (!bseti  || illegal_insn_o);
      // Whole extensions.
      P_dec_zba_illegal:    assert (!zba    || illegal_insn_o);
      P_dec_zbb_illegal:    assert (!zbb    || illegal_insn_o);
      P_dec_zbs_illegal:    assert (!zbs    || illegal_insn_o);
      // Baseline stays legal (a compressed-decode error is the only other source of illegal).
      P_dec_add_legal:      assert (!add || illegal_c_insn_i || !illegal_insn_o);

      C_dec_sh1add: cover (sh1add && illegal_insn_o);
      C_dec_andn:   cover (andn   && illegal_insn_o);
      C_dec_clz:    cover (clz    && illegal_insn_o);
      C_dec_bseti:  cover (bseti  && illegal_insn_o);
      C_dec_zba:    cover (zba    && illegal_insn_o);
      C_dec_zbb:    cover (zbb    && illegal_insn_o);
      C_dec_zbs:    cover (zbs    && illegal_insn_o);
      C_dec_add:    cover (add    && !illegal_c_insn_i && !illegal_insn_o);
    end
  end

endmodule
