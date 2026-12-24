`timescale 1ns/1ps
/* verilator lint_off PINMISSING */
/* verilator lint_off WIDTHEXPAND */
/* verilator lint_off WIDTHTRUNC */
/* verilator lint_off UNUSEDSIGNAL */

module tb_misaligned_pbmt;
  reg clock = 1'b0;
  always #5 clock = ~clock;

  reg reset = 1'b1;

  // =========================================================================
  // Configurable 2-Page Virtual Memory & TLB/PMP Responder
  // Page 0: VPN = 0xffff_ffff_8000_0 (0xffff_ffff_8000_0000 .. 0x0fff)
  // Page 1: VPN = 0xffff_ffff_8000_1 (0xffff_ffff_8000_1000 .. 0x1fff)
  // =========================================================================
  reg [1:0]  cfg_p0_pbmt, cfg_p1_pbmt;   // 2'h0=PMA, 2'h1=NC, 2'h2=IO
  reg        cfg_p0_pf,   cfg_p1_pf;
  reg        cfg_p0_gpf,  cfg_p1_gpf;
  reg        cfg_p0_af,   cfg_p1_af;
  reg [63:0] cfg_p0_gpa_base, cfg_p1_gpa_base;
  reg        cfg_virt;                   // V=1 (VS/VU mode) vs V=0 (S/U mode)

  // LoadUnit stimulus
  reg        ldin_valid = 1'b0;
  reg [11:0] ldin_fuOpType = 12'h006;    // LD (8-byte scalar load)
  reg [63:0] ldin_src0 = 64'h0;
  reg [63:0] ldin_imm  = 64'h0;
  reg [7:0]  ldin_robIdx = 8'h10;

  // StoreUnit stimulus
  reg        stin_valid = 1'b0;
  reg [11:0] stin_fuOpType = 12'h006;    // SD (8-byte scalar store)
  reg [63:0] stin_src0 = 64'h0;
  reg [63:0] stin_imm  = 64'h0;
  reg [7:0]  stin_robIdx = 8'h20;

  // 1-cycle registered DTLB responder for NewLoadUnit (S0 req -> S1 resp)
  wire        ld_tlb_req_valid;
  wire [49:0] ld_tlb_req_vaddr;
  wire [63:0] ld_tlb_req_fullva;
  reg         ld_tlb_resp_valid;
  reg  [47:0] ld_tlb_resp_paddr;
  reg  [63:0] ld_tlb_resp_gpaddr;
  reg  [63:0] ld_tlb_resp_fullva;
  reg  [1:0]  ld_tlb_resp_pbmt;
  reg         ld_tlb_resp_pf;
  reg         ld_tlb_resp_gpf;
  reg         ld_tlb_resp_af;

  always @(posedge clock) begin
    if (reset) begin
      ld_tlb_resp_valid <= 1'b0;
    end else begin
      ld_tlb_resp_valid  <= ld_tlb_req_valid;
      // Sign-extend 39-bit effective VA (simulating TLB preCheck effectiveVa under Sv39)
      ld_tlb_resp_fullva <= {{25{ld_tlb_req_fullva[38]}}, ld_tlb_req_fullva[38:0]};
      if (ld_tlb_req_vaddr[12] == 1'b0) begin
        ld_tlb_resp_paddr  <= {36'h0_8000_0, ld_tlb_req_vaddr[11:0]};
        ld_tlb_resp_gpaddr <= {cfg_p0_gpa_base[63:12], ld_tlb_req_fullva[11:0]};
        ld_tlb_resp_pbmt   <= cfg_p0_pbmt;
        ld_tlb_resp_pf     <= cfg_p0_pf;
        ld_tlb_resp_gpf    <= cfg_p0_gpf;
        ld_tlb_resp_af     <= cfg_p0_af;
      end else begin
        ld_tlb_resp_paddr  <= {36'h0_8000_1, ld_tlb_req_vaddr[11:0]};
        ld_tlb_resp_gpaddr <= {cfg_p1_gpa_base[63:12], ld_tlb_req_vaddr[11:0]};
        ld_tlb_resp_pbmt   <= cfg_p1_pbmt;
        ld_tlb_resp_pf     <= cfg_p1_pf;
        ld_tlb_resp_gpf    <= cfg_p1_gpf;
        ld_tlb_resp_af     <= cfg_p1_af;
      end
    end
  end

  // 1-cycle registered DTLB responder for NewStoreUnit (S0 req -> S1 resp)
  wire        st_tlb_req_valid;
  wire [49:0] st_tlb_req_vaddr;
  wire [63:0] st_tlb_req_fullva;
  reg         st_tlb_resp_valid;
  reg  [47:0] st_tlb_resp_paddr;
  reg  [63:0] st_tlb_resp_gpaddr;
  reg  [63:0] st_tlb_resp_fullva;
  reg  [1:0]  st_tlb_resp_pbmt;
  reg         st_tlb_resp_pf;
  reg         st_tlb_resp_gpf;
  reg         st_tlb_resp_af;

  always @(posedge clock) begin
    if (reset) begin
      st_tlb_resp_valid <= 1'b0;
    end else begin
      st_tlb_resp_valid  <= st_tlb_req_valid;
      st_tlb_resp_fullva <= {{25{st_tlb_req_fullva[38]}}, st_tlb_req_fullva[38:0]};
      if (st_tlb_req_vaddr[12] == 1'b0) begin
        st_tlb_resp_paddr  <= {36'h0_8000_0, st_tlb_req_vaddr[11:0]};
        st_tlb_resp_gpaddr <= {cfg_p0_gpa_base[63:12], st_tlb_req_fullva[11:0]};
        st_tlb_resp_pbmt   <= cfg_p0_pbmt;
        st_tlb_resp_pf     <= cfg_p0_pf;
        st_tlb_resp_gpf    <= cfg_p0_gpf;
        st_tlb_resp_af     <= cfg_p0_af;
      end else begin
        st_tlb_resp_paddr  <= {36'h0_8000_1, st_tlb_req_vaddr[11:0]};
        st_tlb_resp_gpaddr <= {cfg_p1_gpa_base[63:12], st_tlb_req_vaddr[11:0]};
        st_tlb_resp_pbmt   <= cfg_p1_pbmt;
        st_tlb_resp_pf     <= cfg_p1_pf;
        st_tlb_resp_gpf    <= cfg_p1_gpf;
        st_tlb_resp_af     <= cfg_p1_af;
      end
    end
  end

  // LoadUnit -> ROB & ExceptionInfoGen wires
  wire        ld_rob_valid;
  wire        ld_rob_ex_23, ld_rob_ex_21, ld_rob_ex_19, ld_rob_ex_15, ld_rob_ex_13;
  wire        ld_rob_ex_7,  ld_rob_ex_6,  ld_rob_ex_5,  ld_rob_ex_4,  ld_rob_ex_3;
  wire [3:0]  ld_rob_trigger;
  wire        ld_exinfo_valid;
  wire [7:0]  ld_exinfo_robIdx_val;
  wire        ld_exinfo_ex_23, ld_exinfo_ex_21, ld_exinfo_ex_19, ld_exinfo_ex_15, ld_exinfo_ex_13;
  wire        ld_exinfo_ex_7,  ld_exinfo_ex_6,  ld_exinfo_ex_5,  ld_exinfo_ex_4,  ld_exinfo_ex_3;
  wire [63:0] ld_exinfo_vaddr;
  wire        ld_exinfo_vaNeedExt;
  wire        ld_exinfo_isHyper;
  wire [63:0] ld_exinfo_gpaddr;
  wire        ld_exinfo_vsNonLeaf;

  NewLoadUnit u_ldu (
    .clock                                    (clock),
    .reset                                    (reset),
    .io_redirect_valid                        (1'b0),
    .io_ldin_valid                            (ldin_valid),
    .io_ldin_bits_fuOpType                    (ldin_fuOpType),
    .io_ldin_bits_src_0                       (ldin_src0),
    .io_ldin_bits_imm                         (ldin_imm),
    .io_ldin_bits_robIdx_value                (ldin_robIdx),
    .io_ldin_bits_rfWen                       (1'b1),
    .io_tlb_req_valid                         (ld_tlb_req_valid),
    .io_tlb_req_bits_vaddr                    (ld_tlb_req_vaddr),
    .io_tlb_req_bits_fullva                   (ld_tlb_req_fullva),
    .io_tlb_resp_valid                        (ld_tlb_resp_valid),
    .io_tlb_resp_bits_paddr_0                 (ld_tlb_resp_paddr),
    .io_tlb_resp_bits_paddr_1                 (ld_tlb_resp_paddr),
    .io_tlb_resp_bits_gpaddr_0                (ld_tlb_resp_gpaddr),
    .io_tlb_resp_bits_fullva                  (ld_tlb_resp_fullva),
    .io_tlb_resp_bits_pbmt_0                  (ld_tlb_resp_pbmt),
    .io_tlb_resp_bits_miss                    (1'b0),
    .io_tlb_resp_bits_isForVSnonLeafPTE       (1'b0),
    .io_tlb_resp_bits_excp_0_vaNeedExt        (1'b1),
    .io_tlb_resp_bits_excp_0_isHyper          (1'b0),
    .io_tlb_resp_bits_excp_0_gpf_ld           (ld_tlb_resp_gpf),
    .io_tlb_resp_bits_excp_0_pf_ld            (ld_tlb_resp_pf),
    .io_tlb_resp_bits_excp_0_af_ld            (ld_tlb_resp_af),
    .io_pmp_ld                                (1'b0),
    .io_pmp_instr                             (1'b0),
    .io_pmp_mmio                              (1'b0),
    .io_dcache_req_ready                      (1'b1),
    .io_dcache_resp_bits_data                 (128'hCAFE_BABE_DEAD_BEEF_1122_3344_5566_7788),
    .io_dcache_resp_bits_miss                 (1'b0),
    .io_rarNukeQuery_req_ready                (1'b1),
    .io_rawNukeQuery_req_ready                (1'b1),
    .io_ldout_toRob_valid                     (ld_rob_valid),
    .io_ldout_toRob_bits_exceptionVec_23      (ld_rob_ex_23),
    .io_ldout_toRob_bits_exceptionVec_21      (ld_rob_ex_21),
    .io_ldout_toRob_bits_exceptionVec_19      (ld_rob_ex_19),
    .io_ldout_toRob_bits_exceptionVec_15      (ld_rob_ex_15),
    .io_ldout_toRob_bits_exceptionVec_13      (ld_rob_ex_13),
    .io_ldout_toRob_bits_exceptionVec_7       (ld_rob_ex_7),
    .io_ldout_toRob_bits_exceptionVec_6       (ld_rob_ex_6),
    .io_ldout_toRob_bits_exceptionVec_5       (ld_rob_ex_5),
    .io_ldout_toRob_bits_exceptionVec_4       (ld_rob_ex_4),
    .io_ldout_toRob_bits_exceptionVec_3       (ld_rob_ex_3),
    .io_ldout_toRob_bits_trigger              (ld_rob_trigger),
    .io_exceptionInfo_valid                   (ld_exinfo_valid),
    .io_exceptionInfo_bits_robIdx_value       (ld_exinfo_robIdx_val),
    .io_exceptionInfo_bits_exceptionVec_23    (ld_exinfo_ex_23),
    .io_exceptionInfo_bits_exceptionVec_21    (ld_exinfo_ex_21),
    .io_exceptionInfo_bits_exceptionVec_19    (ld_exinfo_ex_19),
    .io_exceptionInfo_bits_exceptionVec_15    (ld_exinfo_ex_15),
    .io_exceptionInfo_bits_exceptionVec_13    (ld_exinfo_ex_13),
    .io_exceptionInfo_bits_exceptionVec_7     (ld_exinfo_ex_7),
    .io_exceptionInfo_bits_exceptionVec_6     (ld_exinfo_ex_6),
    .io_exceptionInfo_bits_exceptionVec_5     (ld_exinfo_ex_5),
    .io_exceptionInfo_bits_exceptionVec_4     (ld_exinfo_ex_4),
    .io_exceptionInfo_bits_exceptionVec_3     (ld_exinfo_ex_3),
    .io_exceptionInfo_bits_vaddr              (ld_exinfo_vaddr),
    .io_exceptionInfo_bits_vaNeedExt          (ld_exinfo_vaNeedExt),
    .io_exceptionInfo_bits_isHyper            (ld_exinfo_isHyper),
    .io_exceptionInfo_bits_gpaddr             (ld_exinfo_gpaddr),
    .io_exceptionInfo_bits_isForVSnonLeafPTE  (ld_exinfo_vsNonLeaf)
  );

  // StoreUnit -> ROB & ExceptionInfoGen wires
  wire        st_rob_valid;
  wire        st_rob_ex_23, st_rob_ex_19, st_rob_ex_15, st_rob_ex_7, st_rob_ex_6, st_rob_ex_3;
  wire [3:0]  st_rob_trigger;
  wire        st_exinfo_valid;
  wire [7:0]  st_exinfo_robIdx_val;
  wire        st_exinfo_ex_23, st_exinfo_ex_19, st_exinfo_ex_15, st_exinfo_ex_7, st_exinfo_ex_6, st_exinfo_ex_3;
  wire [63:0] st_exinfo_vaddr;
  wire        st_exinfo_vaNeedExt;
  wire        st_exinfo_isHyper;
  wire [63:0] st_exinfo_gpaddr;
  wire        st_exinfo_vsNonLeaf;

  NewStoreUnit u_stu (
    .clock                                    (clock),
    .reset                                    (reset),
    .io_redirect_valid                        (1'b0),
    .io_stin_valid                            (stin_valid),
    .io_stin_bits_fuOpType                    (stin_fuOpType),
    .io_stin_bits_src_0                       (stin_src0),
    .io_stin_bits_imm                         (stin_imm),
    .io_stin_bits_robIdx_value                (stin_robIdx),
    .io_stin_bits_sqIdx_value                 (6'h0),
    .io_sqDeqPtr_value                        (6'h0),
    .io_sqAddrReadyPtr_value                  (6'h0),
    .io_toUnalignQueue_ready                  (1'b1),
    .io_tlb_req_valid                         (st_tlb_req_valid),
    .io_tlb_req_bits_vaddr                    (st_tlb_req_vaddr),
    .io_tlb_req_bits_fullva                   (st_tlb_req_fullva),
    .io_tlb_resp_valid                        (st_tlb_resp_valid),
    .io_tlb_resp_bits_paddr_0                 (st_tlb_resp_paddr),
    .io_tlb_resp_bits_gpaddr_0                (st_tlb_resp_gpaddr),
    .io_tlb_resp_bits_fullva                  (st_tlb_resp_fullva),
    .io_tlb_resp_bits_pbmt_0                  (st_tlb_resp_pbmt),
    .io_tlb_resp_bits_miss                    (1'b0),
    .io_tlb_resp_bits_isForVSnonLeafPTE       (1'b0),
    .io_tlb_resp_bits_excp_0_vaNeedExt        (1'b1),
    .io_tlb_resp_bits_excp_0_isHyper          (1'b0),
    .io_tlb_resp_bits_excp_0_gpf_ld           (1'b0),
    .io_tlb_resp_bits_excp_0_gpf_st           (st_tlb_resp_gpf),
    .io_tlb_resp_bits_excp_0_pf_ld            (1'b0),
    .io_tlb_resp_bits_excp_0_pf_st            (st_tlb_resp_pf),
    .io_tlb_resp_bits_excp_0_af_ld            (1'b0),
    .io_tlb_resp_bits_excp_0_af_st            (st_tlb_resp_af),
    .io_pmp_ld                                (1'b0),
    .io_pmp_st                                (1'b0),
    .io_pmp_mmio                              (1'b0),
    .io_stout_toRob_valid                     (st_rob_valid),
    .io_stout_toRob_bits_exceptionVec_23      (st_rob_ex_23),
    .io_stout_toRob_bits_exceptionVec_19      (st_rob_ex_19),
    .io_stout_toRob_bits_exceptionVec_15      (st_rob_ex_15),
    .io_stout_toRob_bits_exceptionVec_7       (st_rob_ex_7),
    .io_stout_toRob_bits_exceptionVec_6       (st_rob_ex_6),
    .io_stout_toRob_bits_exceptionVec_3       (st_rob_ex_3),
    .io_stout_toRob_bits_trigger              (st_rob_trigger),
    .io_exceptionInfo_valid                   (st_exinfo_valid),
    .io_exceptionInfo_bits_robIdx_value       (st_exinfo_robIdx_val),
    .io_exceptionInfo_bits_exceptionVec_23    (st_exinfo_ex_23),
    .io_exceptionInfo_bits_exceptionVec_19    (st_exinfo_ex_19),
    .io_exceptionInfo_bits_exceptionVec_15    (st_exinfo_ex_15),
    .io_exceptionInfo_bits_exceptionVec_7     (st_exinfo_ex_7),
    .io_exceptionInfo_bits_exceptionVec_6     (st_exinfo_ex_6),
    .io_exceptionInfo_bits_exceptionVec_3     (st_exinfo_ex_3),
    .io_exceptionInfo_bits_vaddr              (st_exinfo_vaddr),
    .io_exceptionInfo_bits_vaNeedExt          (st_exinfo_vaNeedExt),
    .io_exceptionInfo_bits_isHyper            (st_exinfo_isHyper),
    .io_exceptionInfo_bits_gpaddr             (st_exinfo_gpaddr),
    .io_exceptionInfo_bits_isForVSnonLeafPTE  (st_exinfo_vsNonLeaf)
  );

  // ExceptionInfoGen (GenExceptionVa under Sv39 / Sv39x4)
  wire [63:0] csr_memExceptionVAddr;
  wire [63:0] csr_memExceptionGPAddr;
  wire        csr_memExceptionIsForVSnonLeafPTE;

  ExceptionInfoGen u_exgen (
    .clock                                    (clock),
    .reset                                    (reset),
    .io_redirect_valid                        (1'b0),
    .io_fromCsr_satp_mode                     (4'h8),      // Sv39
    .io_fromCsr_vsatp_mode                    (4'h8),      // Sv39
    .io_fromCsr_hgatp_mode                    (4'h8),      // Sv39x4
    .io_fromCsr_priv_virt                     (cfg_virt),
    .io_fromCsr_priv_dmode                    (2'h1),      // S/VS-mode
    .io_req_0_valid                           (ld_exinfo_valid),
    .io_req_0_bits_robIdx_value               (ld_exinfo_robIdx_val),
    .io_req_0_bits_exceptionVec_23            (ld_exinfo_ex_23),
    .io_req_0_bits_exceptionVec_21            (ld_exinfo_ex_21),
    .io_req_0_bits_exceptionVec_19            (ld_exinfo_ex_19),
    .io_req_0_bits_exceptionVec_15            (ld_exinfo_ex_15),
    .io_req_0_bits_exceptionVec_13            (ld_exinfo_ex_13),
    .io_req_0_bits_exceptionVec_7             (ld_exinfo_ex_7),
    .io_req_0_bits_exceptionVec_6             (ld_exinfo_ex_6),
    .io_req_0_bits_exceptionVec_5             (ld_exinfo_ex_5),
    .io_req_0_bits_exceptionVec_4             (ld_exinfo_ex_4),
    .io_req_0_bits_exceptionVec_3             (ld_exinfo_ex_3),
    .io_req_0_bits_vaddr                      (ld_exinfo_vaddr),
    .io_req_0_bits_vaNeedExt                  (ld_exinfo_vaNeedExt),
    .io_req_0_bits_isHyper                    (ld_exinfo_isHyper),
    .io_req_0_bits_gpaddr                     (ld_exinfo_gpaddr),
    .io_req_0_bits_isForVSnonLeafPTE          (ld_exinfo_vsNonLeaf),
    .io_req_3_valid                           (st_exinfo_valid),
    .io_req_3_bits_robIdx_value               (st_exinfo_robIdx_val),
    .io_req_3_bits_exceptionVec_23            (st_exinfo_ex_23),
    .io_req_3_bits_exceptionVec_19            (st_exinfo_ex_19),
    .io_req_3_bits_exceptionVec_15            (st_exinfo_ex_15),
    .io_req_3_bits_exceptionVec_7             (st_exinfo_ex_7),
    .io_req_3_bits_exceptionVec_6             (st_exinfo_ex_6),
    .io_req_3_bits_exceptionVec_3             (st_exinfo_ex_3),
    .io_req_3_bits_vaddr                      (st_exinfo_vaddr),
    .io_req_3_bits_vaNeedExt                  (st_exinfo_vaNeedExt),
    .io_req_3_bits_isHyper                    (st_exinfo_isHyper),
    .io_req_3_bits_gpaddr                     (st_exinfo_gpaddr),
    .io_req_3_bits_isForVSnonLeafPTE          (st_exinfo_vsNonLeaf),
    .io_exceptionInfo_vaddr                   (csr_memExceptionVAddr),
    .io_exceptionInfo_gpaddr                  (csr_memExceptionGPAddr),
    .io_exceptionInfo_isForVSnonLeafPTE       (csr_memExceptionIsForVSnonLeafPTE)
  );

  // ROB architectural exception priority latch (matching XiangShan NewCSR highPrioTrapNO)
  reg        latched_rob_valid;
  reg [62:0] latched_highPrioTrapNO;
  reg [3:0]  latched_trigger;

  function automatic [62:0] prio_encode_ld(
    input b3, input b13, input b21, input b5, input b19, input b4
  );
    if (b3)       prio_encode_ld = 63'd3;
    else if (b13) prio_encode_ld = 63'd13;
    else if (b21) prio_encode_ld = 63'd21;
    else if (b5)  prio_encode_ld = 63'd5;
    else if (b19) prio_encode_ld = 63'd19;
    else if (b4)  prio_encode_ld = 63'd4;
    else          prio_encode_ld = 63'd63;
  endfunction

  function automatic [62:0] prio_encode_st(
    input b3, input b15, input b23, input b7, input b19, input b6
  );
    if (b3)       prio_encode_st = 63'd3;
    else if (b15) prio_encode_st = 63'd15;
    else if (b23) prio_encode_st = 63'd23;
    else if (b7)  prio_encode_st = 63'd7;
    else if (b19) prio_encode_st = 63'd19;
    else if (b6)  prio_encode_st = 63'd6;
    else          prio_encode_st = 63'd63;
  endfunction

  always @(posedge clock) begin
    if (reset) begin
      latched_rob_valid      <= 1'b0;
      latched_highPrioTrapNO <= 63'd63;
      latched_trigger        <= 4'hf;
    end else if (ld_rob_valid) begin
      latched_rob_valid      <= 1'b1;
      latched_highPrioTrapNO <= prio_encode_ld(
        ld_rob_ex_3, ld_rob_ex_13, ld_rob_ex_21, ld_rob_ex_5, ld_rob_ex_19, ld_rob_ex_4
      );
      latched_trigger        <= ld_rob_trigger;
    end else if (st_rob_valid) begin
      latched_rob_valid      <= 1'b1;
      latched_highPrioTrapNO <= prio_encode_st(
        st_rob_ex_3, st_rob_ex_15, st_rob_ex_23, st_rob_ex_7, st_rob_ex_19, st_rob_ex_6
      );
      latched_trigger        <= st_rob_trigger;
    end
  end

  // NewCSR TrapEntryMEventModule & TrapEntryHSEventModule
  wire [62:0] out_mcause_code;
  wire [63:0] out_mtval;
  wire [63:0] out_mtval2;
  wire [63:0] out_mtinst;

  TrapEntryMEventModule u_trap_m (
    .valid                            (latched_rob_valid),
    .in_causeNO_Interrupt             (1'b0),
    .in_causeNO_ExceptionCode         (latched_highPrioTrapNO),
    .in_trapPc                        (51'h000_8000_0100),
    .in_trigger                       (latched_trigger),
    .in_iMode_PRVM                    (2'h1),
    .in_iMode_V                       (cfg_virt),
    .in_dMode_V                       (cfg_virt),
    .in_privState_PRVM                (2'h1),
    .in_privState_V                   (cfg_virt),
    .in_hgatp_MODE                    (4'h8),
    .in_oldSatp_MODE                  (4'h8),
    .in_oldVsatp_MODE                 (4'h8),
    .in_memExceptionVAddr             (csr_memExceptionVAddr),
    .in_memExceptionGPAddr            (csr_memExceptionGPAddr),
    .in_memExceptionIsForVSnonLeafPTE (csr_memExceptionIsForVSnonLeafPTE),
    .out_mcause_bits_ExceptionCode    (out_mcause_code),
    .out_mtval_bits_ALL               (out_mtval),
    .out_mtval2_bits_ALL              (out_mtval2),
    .out_mtinst_bits_ALL              (out_mtinst)
  );

  wire [62:0] out_scause_code;
  wire [63:0] out_stval;
  wire [63:0] out_htval;
  wire [63:0] out_htinst;

  TrapEntryHSEventModule u_trap_hs (
    .valid                            (latched_rob_valid),
    .in_causeNO_Interrupt             (1'b0),
    .in_causeNO_ExceptionCode         (latched_highPrioTrapNO),
    .in_trapPc                        (51'h000_8000_0100),
    .in_trigger                       (latched_trigger),
    .in_iMode_PRVM                    (2'h1),
    .in_iMode_V                       (cfg_virt),
    .in_dMode_V                       (cfg_virt),
    .in_privState_PRVM                (2'h1),
    .in_privState_V                   (cfg_virt),
    .in_hgatp_MODE                    (4'h8),
    .in_oldSatp_MODE                  (4'h8),
    .in_oldVsatp_MODE                 (4'h8),
    .in_memExceptionVAddr             (csr_memExceptionVAddr),
    .in_memExceptionGPAddr            (csr_memExceptionGPAddr),
    .in_memExceptionIsForVSnonLeafPTE (csr_memExceptionIsForVSnonLeafPTE),
    .out_scause_bits_ExceptionCode    (out_scause_code),
    .out_stval_bits_ALL               (out_stval),
    .out_htval_bits_ALL               (out_htval),
    .out_htinst_bits_ALL              (out_htinst)
  );

  // =========================================================================
  // Test Driver & Architectural Checker
  // =========================================================================
  integer fail_cnt = 0;
  integer pass_cnt = 0;

  task automatic do_reset();
    begin
      ldin_valid = 1'b0;
      stin_valid = 1'b0;
      reset = 1'b1;
      repeat (3) @(posedge clock);
      #1 reset = 1'b0;
      @(posedge clock);
    end
  endtask

  task automatic run_ld(input [63:0] base, input [63:0] offset);
    begin
      @(negedge clock);
      ldin_valid    = 1'b1;
      ldin_fuOpType = 12'h006; // LD (8B)
      ldin_src0     = base;
      ldin_imm      = offset;
      @(negedge clock);
      ldin_valid    = 1'b0;
      repeat (10) @(posedge clock);
      #1;
    end
  endtask

  task automatic run_st(input [63:0] base, input [63:0] offset);
    begin
      @(negedge clock);
      stin_valid    = 1'b1;
      stin_fuOpType = 12'h006; // SD (8B)
      stin_src0     = base;
      stin_imm      = offset;
      @(negedge clock);
      stin_valid    = 1'b0;
      repeat (12) @(posedge clock);
      #1;
    end
  endtask

  task automatic check_trap(
    input string name,
    input [62:0] exp_cause,
    input [63:0] exp_tval,
    input [63:0] exp_htval,
    input        check_hs
  );
    reg [62:0] got_cause;
    reg [63:0] got_tval;
    reg [63:0] got_htval;
    begin
      got_cause = check_hs ? out_scause_code : out_mcause_code;
      got_tval  = check_hs ? out_stval       : out_mtval;
      got_htval = check_hs ? out_htval       : out_mtval2;
      if (!latched_rob_valid ||
          got_cause !== exp_cause ||
          got_tval  !== exp_tval  ||
          got_htval !== exp_htval) begin
        $display("[FAIL] %s: valid=%0d cause=%0d(exp %0d) xtval=0x%016x(exp 0x%016x) xtval2/htval=0x%016x(exp 0x%016x)",
                 name, latched_rob_valid, got_cause, exp_cause, got_tval, exp_tval, got_htval, exp_htval);
        fail_cnt = fail_cnt + 1;
      end else begin
        $display("[PASS] %s: valid=%0d cause=%0d xtval=0x%016x xtval2/htval=0x%016x",
                 name, latched_rob_valid, got_cause, got_tval, got_htval);
        pass_cnt = pass_cnt + 1;
      end
    end
  endtask

  initial begin
    // -----------------------------------------------------------------------
    // TEST 1: S-mode cross-page LD 0xffff_ffff_8000_0ffd (Page 0 = PMA, Page 1 = NC)
    // Spec: mcause = 4 (loadAddrMisaligned), mtval = 0xffff_ffff_8000_0ffd
    // -----------------------------------------------------------------------
    cfg_virt = 1'b0;
    cfg_p0_pbmt = 2'h0; cfg_p0_pf = 1'b0; cfg_p0_gpf = 1'b0; cfg_p0_af = 1'b0; cfg_p0_gpa_base = 64'h0000_0001_0000_0000;
    cfg_p1_pbmt = 2'h1; cfg_p1_pf = 1'b0; cfg_p1_gpf = 1'b0; cfg_p1_af = 1'b0; cfg_p1_gpa_base = 64'h0000_0001_0000_1000;
    do_reset();
    run_ld(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T1_S_LD_PMA_to_NC_mtval", 63'd4, 64'hffff_ffff_8000_0ffd, 64'h0, 1'b0);

    // -----------------------------------------------------------------------
    // TEST 2: S-mode cross-page SD 0xffff_ffff_8000_0ffd (Page 0 = PMA, Page 1 = NC)
    // Spec: mcause = 6 (storeAddrMisaligned), mtval = 0xffff_ffff_8000_0ffd
    // -----------------------------------------------------------------------
    cfg_virt = 1'b0;
    cfg_p0_pbmt = 2'h0; cfg_p0_pf = 1'b0; cfg_p0_gpf = 1'b0; cfg_p0_af = 1'b0;
    cfg_p1_pbmt = 2'h1; cfg_p1_pf = 1'b0; cfg_p1_gpf = 1'b0; cfg_p1_af = 1'b0;
    do_reset();
    run_st(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T2_S_SD_PMA_to_NC_mtval", 63'd6, 64'hffff_ffff_8000_0ffd, 64'h0, 1'b0);

    // -----------------------------------------------------------------------
    // TEST 3: VS-mode (V=1) cross-page LD 0xffff_ffff_8000_0ffd (Page 0 = PMA, Page 1 = NC)
    // Spec: scause = 4 (loadAddrMisaligned), stval = 0xffff_ffff_8000_0ffd
    // -----------------------------------------------------------------------
    cfg_virt = 1'b1;
    cfg_p0_pbmt = 2'h0; cfg_p0_pf = 1'b0; cfg_p0_gpf = 1'b0; cfg_p0_af = 1'b0; cfg_p0_gpa_base = 64'h0000_0001_0000_0000;
    cfg_p1_pbmt = 2'h1; cfg_p1_pf = 1'b0; cfg_p1_gpf = 1'b0; cfg_p1_af = 1'b0; cfg_p1_gpa_base = 64'h0000_0001_0000_1000;
    do_reset();
    run_ld(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T3_VS_LD_PMA_to_NC_stval", 63'd4, 64'hffff_ffff_8000_0ffd, 64'h0, 1'b1);

    // -----------------------------------------------------------------------
    // TEST 4: VS-mode (V=1) cross-page SD 0xffff_ffff_8000_0ffd (Page 0 = PMA, Page 1 = NC)
    // Spec: scause = 6 (storeAddrMisaligned), stval = 0xffff_ffff_8000_0ffd
    // -----------------------------------------------------------------------
    cfg_virt = 1'b1;
    cfg_p0_pbmt = 2'h0; cfg_p0_pf = 1'b0; cfg_p0_gpf = 1'b0; cfg_p0_af = 1'b0;
    cfg_p1_pbmt = 2'h1; cfg_p1_pf = 1'b0; cfg_p1_gpf = 1'b0; cfg_p1_af = 1'b0;
    do_reset();
    run_st(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T4_VS_SD_PMA_to_NC_stval", 63'd6, 64'hffff_ffff_8000_0ffd, 64'h0, 1'b1);

    // -----------------------------------------------------------------------
    // CONTROL 5: Cross-page LD/SD 0xffff_ffff_8000_0ffd (Page 0 = PMA, Page 1 = PageFault)
    // Spec: page-fault on misaligned access reports faulting second-page VA 0xffff_ffff_8000_1000
    // -----------------------------------------------------------------------
    cfg_virt = 1'b0;
    cfg_p0_pbmt = 2'h0; cfg_p0_pf = 1'b0; cfg_p0_gpf = 1'b0; cfg_p0_af = 1'b0;
    cfg_p1_pbmt = 2'h0; cfg_p1_pf = 1'b1; cfg_p1_gpf = 1'b0; cfg_p1_af = 1'b0;
    do_reset();
    run_ld(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T5_CTRL_LD_PMA_to_PF_portion_va", 63'd13, 64'hffff_ffff_8000_1000, 64'h0, 1'b1);
    do_reset();
    run_st(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T6_CTRL_SD_PMA_to_PF_portion_va", 63'd15, 64'hffff_ffff_8000_1000, 64'h0, 1'b1);

    // -----------------------------------------------------------------------
    // CONTROL 7: Cross-page LD 0xffff_ffff_8000_0ffd (Page 0 = NC, Page 1 = PMA)
    // Spec: mcause = 4, mtval = 0xffff_ffff_8000_0ffd
    // -----------------------------------------------------------------------
    cfg_virt = 1'b0;
    cfg_p0_pbmt = 2'h1; cfg_p0_pf = 1'b0; cfg_p0_gpf = 1'b0; cfg_p0_af = 1'b0;
    cfg_p1_pbmt = 2'h0; cfg_p1_pf = 1'b0; cfg_p1_gpf = 1'b0; cfg_p1_af = 1'b0;
    do_reset();
    run_ld(64'hffff_ffff_8000_0ff0, 64'h0000_0000_0000_000d);
    check_trap("T7_CTRL_LD_NC_to_PMA_mtval", 63'd4, 64'hffff_ffff_8000_0ffd, 64'h0, 1'b0);

    $display("SUMMARY: pass=%0d fail=%0d", pass_cnt, fail_cnt);
    if (fail_cnt != 0) $fatal(1, "MISMATCH_DETECTED");
    $finish;
  end
endmodule
