// Copyright (c) 2026 S. B. Mahafuj Bondhon
// SPDX-License-Identifier: Apache-2.0 WITH SHL-2.1
//
// Full-core formal harness. Instantiates cve2_top as tb/core/cv32e20_tb_wrapper.sv does (same
// parameters and the same boot/debug addresses, hart ID and test_en tie-off), minus the
// simulation-only parts: no mm_ram, no tracer and no Spike tandem. Every other input is free:
// the core can fetch any instruction word and see any bus response, bus error, interrupt, NMI
// or debug request. (The TB ties irq_nm_i, instr_err_i and data_err_i to 0; leaving them free
// is a superset of that environment.) The checkers bound by fv_binds.sv (cve2_decoder,
// cve2_cs_registers) are checked inside the core.

module fv_cve2_top_harness #(
  // Same values as cv32e20_tb_wrapper.
  parameter logic [31:0] BOOT_ADDR           = 32'h0000_0080,
  parameter logic [31:0] DM_HALTADDRESS      = 32'h1A11_0800,
  parameter logic [31:0] DM_EXCEPTIONADDRESS = 32'h1A14_0000,
  parameter logic [31:0] HART_ID             = 32'h0000_0000
) (
  input logic        clk_i,
  input logic        rst_ni,
  input logic        fetch_enable_i,
  // Instruction bus (free)
  input logic        instr_gnt_i,
  input logic        instr_rvalid_i,
  input logic [31:0] instr_rdata_i,
  input logic        instr_err_i,
  // Data bus (free)
  input logic        data_gnt_i,
  input logic        data_rvalid_i,
  input logic [31:0] data_rdata_i,
  input logic        data_err_i,
  // Interrupts, NMI and debug request (free)
  input logic        irq_software_i,
  input logic        irq_timer_i,
  input logic        irq_external_i,
  input logic [15:0] irq_fast_i,
  input logic        irq_nm_i,
  input logic        debug_req_i
);
  import cve2_pkg::*;

  cve2_top #(
    .MHPMCounterNum   (10),
    .MHPMCounterWidth (40),
    .RV32E            (1'b0),
    .RV32M            (RV32MFast)
  ) u_cve2_top (
    .clk_i               (clk_i),
    .rst_ni              (rst_ni),
    .test_en_i           (1'b0),
    .ram_cfg_i           ('0),
    .hart_id_i           (HART_ID),
    .boot_addr_i         (BOOT_ADDR),

    .instr_req_o         (),
    .instr_gnt_i         (instr_gnt_i),
    .instr_rvalid_i      (instr_rvalid_i),
    .instr_addr_o        (),
    .instr_rdata_i       (instr_rdata_i),
    .instr_err_i         (instr_err_i),

    .data_req_o          (),
    .data_gnt_i          (data_gnt_i),
    .data_rvalid_i       (data_rvalid_i),
    .data_we_o           (),
    .data_be_o           (),
    .data_addr_o         (),
    .data_wdata_o        (),
    .data_rdata_i        (data_rdata_i),
    .data_err_i          (data_err_i),

    // CV-X-IF is disabled (XInterface=0); the TB wrapper leaves these open.
    .x_issue_valid_o     (),
    .x_issue_ready_i     (1'b0),
    .x_issue_req_o       (),
    .x_issue_resp_i      ('0),
    .x_register_o        (),
    .x_commit_valid_o    (),
    .x_commit_o          (),
    .x_result_valid_i    (1'b0),
    .x_result_ready_o    (),
    .x_result_i          ('0),

    .irq_software_i      (irq_software_i),
    .irq_timer_i         (irq_timer_i),
    .irq_external_i      (irq_external_i),
    .irq_fast_i          (irq_fast_i),
    .irq_nm_i            (irq_nm_i),

    .debug_req_i         (debug_req_i),
    .debug_halted_o      (),
    .dm_halt_addr_i      (DM_HALTADDRESS),
    .dm_exception_addr_i (DM_EXCEPTIONADDRESS),
    .crash_dump_o        (),

    .fetch_enable_i      (fetch_enable_i),
    .core_sleep_o        ()
  );

  // Reset is asserted in the first cycle; after that it is unconstrained.
  logic init = 1'b1;
  always_ff @(posedge clk_i) init <= 1'b0;

  always_comb begin
    A_reset_first_cycle: assume (!init || !rst_ni);
  end

endmodule
