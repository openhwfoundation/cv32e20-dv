// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Formal model of cve2_clock_gate, used by the fv flow in place of rtl/cve2_clock_gate.sv.
//
// The RTL cell is a latch-based gate (clk_o = clk_i & latched enable). smtbmc models every
// flop on one global clock and rejects a derived clock unless clk2fflogic is used, which
// doubles the unrolling depth. Here the gate always passes the clock. Gating only stalls the
// core: every state the gated core can reach is also reachable with the gate open, so
// assertions over the state (all of the fv checkers) remain sound.

module cve2_clock_gate (
  input  logic clk_i,
  input  logic en_i,
  input  logic scan_cg_en_i,
  output logic clk_o
);

  logic unused_en;
  assign unused_en = en_i | scan_cg_en_i;
  assign clk_o     = clk_i;

endmodule
