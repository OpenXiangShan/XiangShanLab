`timescale 1ns/1ps

module automatic tb_traptval_flush;
  reg         clock = 0;
  always #5 clock = ~clock;

  reg         reset;
  reg         flush_valid;
  reg         flush_level;
  reg         flush_igpf;
  reg         flush_ipf;
  reg         flush_iaf;
  reg         flush_flag;
  reg  [7:0]  flush_val;
  reg         flush_former;
  reg  [63:0] flush_target;

  reg         deq_flag;
  reg  [7:0]  deq_val;
  reg         deq_former;

  reg         tpc_valid;
  reg  [63:0] tpc_pc;
  reg         tpc_ipf;
  reg         tpc_iaf;
  reg         tpc_igpf;
  reg         io_clear;

  wire [63:0] orig_tval;
  wire [63:0] naive_tval;
  wire        naive_assert_ok;
  wire [63:0] cert_tval;
  wire        cert_assert_ok;

  // Untouched upstream TrapTvalMod.sv from elaborated XiangShan DefaultConfig
  TrapTvalMod u_orig (
    .clock                                       (clock),
    .reset                                       (reset),
    .io_fromCtrlBlock_flush_valid                (flush_valid),
    .io_fromCtrlBlock_flush_bits_backendIGPF     (flush_igpf),
    .io_fromCtrlBlock_flush_bits_backendIPF      (flush_ipf),
    .io_fromCtrlBlock_flush_bits_backendIAF      (flush_iaf),
    .io_fromCtrlBlock_flush_bits_robIdx_flag     (flush_flag),
    .io_fromCtrlBlock_flush_bits_robIdx_value    (flush_val),
    .io_fromCtrlBlock_flush_bits_robIdx_isFormer (flush_former),
    .io_fromCtrlBlock_flush_bits_fullTarget      (flush_target),
    .io_fromCtrlBlock_robDeqPtr_flag             (deq_flag),
    .io_fromCtrlBlock_robDeqPtr_value            (deq_val),
    .io_fromCtrlBlock_robDeqPtr_isFormer         (deq_former),
    .io_targetPc_valid                           (tpc_valid),
    .io_targetPc_bits_pc                         (tpc_pc),
    .io_targetPc_bits_raiseIPF                   (tpc_ipf),
    .io_targetPc_bits_raiseIAF                   (tpc_iaf),
    .io_targetPc_bits_raiseIGPF                  (tpc_igpf),
    .io_clear                                    (io_clear),
    .io_tval                                     (orig_tval)
  );
  wire orig_assert_ok = ~(io_clear & ~reset & ~u_orig.valid);

  TrapTvalModNaiveFix u_naive (
    .clock                                       (clock),
    .reset                                       (reset),
    .io_fromCtrlBlock_flush_valid                (flush_valid),
    .io_fromCtrlBlock_flush_bits_level           (flush_level),
    .io_fromCtrlBlock_flush_bits_backendIGPF     (flush_igpf),
    .io_fromCtrlBlock_flush_bits_backendIPF      (flush_ipf),
    .io_fromCtrlBlock_flush_bits_backendIAF      (flush_iaf),
    .io_fromCtrlBlock_flush_bits_robIdx_flag     (flush_flag),
    .io_fromCtrlBlock_flush_bits_robIdx_value    (flush_val),
    .io_fromCtrlBlock_flush_bits_robIdx_isFormer (flush_former),
    .io_fromCtrlBlock_flush_bits_fullTarget      (flush_target),
    .io_fromCtrlBlock_robDeqPtr_flag             (deq_flag),
    .io_fromCtrlBlock_robDeqPtr_value            (deq_val),
    .io_fromCtrlBlock_robDeqPtr_isFormer         (deq_former),
    .io_targetPc_valid                           (tpc_valid),
    .io_targetPc_bits_pc                         (tpc_pc),
    .io_targetPc_bits_raiseIPF                   (tpc_ipf),
    .io_targetPc_bits_raiseIAF                   (tpc_iaf),
    .io_targetPc_bits_raiseIGPF                  (tpc_igpf),
    .io_clear                                    (io_clear),
    .io_tval                                     (naive_tval),
    .io_assert_valid_ok                          (naive_assert_ok)
  );

  TrapTvalModFix u_cert (
    .clock                                       (clock),
    .reset                                       (reset),
    .io_fromCtrlBlock_flush_valid                (flush_valid),
    .io_fromCtrlBlock_flush_bits_level           (flush_level),
    .io_fromCtrlBlock_flush_bits_backendIGPF     (flush_igpf),
    .io_fromCtrlBlock_flush_bits_backendIPF      (flush_ipf),
    .io_fromCtrlBlock_flush_bits_backendIAF      (flush_iaf),
    .io_fromCtrlBlock_flush_bits_robIdx_flag     (flush_flag),
    .io_fromCtrlBlock_flush_bits_robIdx_value    (flush_val),
    .io_fromCtrlBlock_flush_bits_robIdx_isFormer (flush_former),
    .io_fromCtrlBlock_flush_bits_fullTarget      (flush_target),
    .io_fromCtrlBlock_robDeqPtr_flag             (deq_flag),
    .io_fromCtrlBlock_robDeqPtr_value            (deq_val),
    .io_fromCtrlBlock_robDeqPtr_isFormer         (deq_former),
    .io_targetPc_valid                           (tpc_valid),
    .io_targetPc_bits_pc                         (tpc_pc),
    .io_targetPc_bits_raiseIPF                   (tpc_ipf),
    .io_targetPc_bits_raiseIAF                   (tpc_iaf),
    .io_targetPc_bits_raiseIGPF                  (tpc_igpf),
    .io_clear                                    (io_clear),
    .io_tval                                     (cert_tval),
    .io_assert_valid_ok                          (cert_assert_ok)
  );

  task automatic clear_inputs();
    flush_valid = 0; flush_level = 0;
    flush_igpf = 0; flush_ipf = 0; flush_iaf = 0;
    flush_flag = 0; flush_val = 0; flush_former = 1; flush_target = 64'h0;
    deq_flag = 0; deq_val = 0; deq_former = 1;
    tpc_valid = 0; tpc_pc = 64'h0; tpc_ipf = 0; tpc_iaf = 0; tpc_igpf = 0;
    io_clear = 0;
  endtask

  task automatic do_reset();
    clear_inputs();
    reset = 1;
    @(posedge clock); #1;
    @(posedge clock); #1;
    reset = 0;
  endtask

  function automatic int abs_slot(input bit flg, input logic [7:0] val, input bit fmr);
    return (int'(flg) * 320) + (int'(val) * 2) + (fmr ? 0 : 1);
  endfunction

  function automatic bit slot_before(
    input bit f1, input logic [7:0] v1, input bit m1,
    input bit f2, input logic [7:0] v2, input bit m2
  );
    return (f1 ^ f2 ^ (v1 < v2)) | ((f1 == f2) & (v1 == v2) & m1 & ~m2);
  endfunction

  integer orig_tval_errs = 0, orig_assert_errs = 0;
  integer naive_tval_errs = 0, naive_assert_errs = 0;
  integer cert_tval_errs = 0, cert_assert_errs = 0;

  initial begin
    // =========================================================================
    // DIRECTED TEST 1: Same-Slot flushItself Reproducer (speculative JALR -> flushItself at R1 -> architectural JALR -> trap)
    // =========================================================================
    do_reset();
    // Cycle 0: Speculative JALR at R1=(flag=1, val=127, isFormer=1) jumps to non-canonical 0xDEAD_BEEF_0000_1000
    flush_valid = 1; flush_level = 0; flush_ipf = 1;
    flush_flag = 1; flush_val = 8'd127; flush_former = 1;
    flush_target = 64'hDEAD_BEEF_0000_1000;
    @(posedge clock); #1;

    // Cycle 1: Interrupt taken at R1 before R1 commits -> flushItself (level=1) at R1, clear=0
    clear_inputs();
    flush_valid = 1; flush_level = 1;
    flush_flag = 1; flush_val = 8'd127; flush_former = 1;
    @(posedge clock); #1;

    // Cycle 2: ROB re-allocates from R1; architectural JALR at R_new=(flag=1, val=130, isFormer=1) jumps to 0xCAFE_BABE_0000_2000
    clear_inputs();
    flush_valid = 1; flush_level = 0; flush_ipf = 1;
    flush_flag = 1; flush_val = 8'd130; flush_former = 1;
    flush_target = 64'hCAFE_BABE_0000_2000;
    @(posedge clock); #1;

    // Cycle 3 (T2 of trap on I_mal at R_mal=131) & Cycle 4 (T3: io_clear=1, CSR reads io_tval!)
    clear_inputs();
    flush_valid = 1; flush_level = 1;
    flush_flag = 1; flush_val = 8'd131; flush_former = 1;
    @(posedge clock); #1;

    clear_inputs();
    io_clear = 1;
    #1;
    $display("[Test1 Same-Slot flushItself] EXP=0xCAFEBABE00002000 | ORIG=0x%016x (ok=%0d) | NAIVE=0x%016x (ok=%0d) | FIX=0x%016x (ok=%0d)",
             orig_tval, orig_assert_ok, naive_tval, naive_assert_ok, cert_tval, cert_assert_ok);
    @(posedge clock); #1;

    // =========================================================================
    // DIRECTED TEST 2: Negative Control / Patch Gate (malformed xtvec T4 -> T2' flushItself at R0 -> T3' io_clear=1)
    // =========================================================================
    do_reset();
    // T4 of Trap 1: malformed stvec = 0xBAD0_TVEC_0000_0000 at robDeqPtr R0=(0, 42, 1)
    deq_flag = 0; deq_val = 8'd42; deq_former = 1;
    tpc_valid = 1; tpc_pc = 64'hBAD0_7EC0_0000_0000; tpc_ipf = 1;
    @(posedge clock); #1;

    // T2' of Trap 2 (first fetch from bad stvec enqueued at R0=(0, 42, 1) traps!): flushItself at R0
    clear_inputs();
    flush_valid = 1; flush_level = 1;
    flush_flag = 0; flush_val = 8'd42; flush_former = 1;
    @(posedge clock); #1;

    // T3' of Trap 2: io_clear=1 arrives 1 cycle after flush!
    clear_inputs();
    io_clear = 1;
    #1;
    $display("[Test2 xtvec T2->T3 Gate] EXP=0xBAD07EC000000000 (ok=1) | ORIG=0x%016x (ok=%0d) | NAIVE=0x%016x (ok=%0d) | FIX=0x%016x (ok=%0d)",
             orig_tval, orig_assert_ok, naive_tval, naive_assert_ok, cert_tval, cert_assert_ok);
    @(posedge clock); #1;

    // =========================================================================
    // DIRECTED TEST 3: Negative Control (normal JALR commit at R1 -> I_mal trap at R2=R1+1, T2->T3)
    // =========================================================================
    do_reset();
    flush_valid = 1; flush_level = 0; flush_ipf = 1;
    flush_flag = 0; flush_val = 8'd159; flush_former = 1; // test wrap-around 159 -> 0 with flag flip!
    flush_target = 64'hABCD_EF01_2345_6780;
    @(posedge clock); #1;

    // T2 of trap at R2=(flag=1, val=0, isFormer=1)
    clear_inputs();
    flush_valid = 1; flush_level = 1;
    flush_flag = 1; flush_val = 8'd0; flush_former = 1;
    @(posedge clock); #1;

    // T3 of trap at R2: io_clear=1
    clear_inputs();
    io_clear = 1;
    #1;
    $display("[Test3 Wrap Commit Gate ] EXP=0xABCDEF0123456780 (ok=1) | ORIG=0x%016x (ok=%0d) | NAIVE=0x%016x (ok=%0d) | FIX=0x%016x (ok=%0d)",
             orig_tval, orig_assert_ok, naive_tval, naive_assert_ok, cert_tval, cert_assert_ok);
    @(posedge clock); #1;

    // =========================================================================
    // TEST 4: 200,000-Transaction Constrained-Random Whole-Pipeline Simulation (160-entry circular ROB)
    // =========================================================================
    do_reset();
    begin : fuzz_blk
      automatic bit cur_flag = 0;
      automatic logic [7:0] cur_val = 0;
      automatic bit has_arch_mal = 0;
      automatic bit mal_from_xtvec = 0;
      automatic bit mal_flag = 0;
      automatic logic [7:0] mal_val = 0;
      automatic bit mal_former = 1;
      automatic logic [63:0] exp_tval = 64'h0;
      automatic int unsigned rng = 32'hC0FFEE42;

      for (int tx = 0; tx < 200000; tx++) begin
        rng ^= (rng << 13); rng ^= (rng >> 17); rng ^= (rng << 5);
        clear_inputs();
        deq_flag = cur_flag; deq_val = cur_val; deq_former = 1;

        if (!has_arch_mal) begin
          // Either start a speculative/architectural jump fault (70%) or an xtvec trap fault (30%)
          if ((rng % 10) < 7) begin
            int offset = (rng >> 8) % 20; // speculative age ahead of deqPtr (0..19 entries)
            int v = int'(cur_val) + offset;
            bit f = cur_flag;
            if (v >= 160) begin v -= 160; f = ~f; end
            mal_flag = f; mal_val = v[7:0]; mal_former = ((rng >> 16) & 1) ? 1'b1 : 1'b0;
            exp_tval = {32'hF000_0000 + tx[31:0], rng};
            flush_valid = 1; flush_level = 0; flush_ipf = 1;
            flush_flag = mal_flag; flush_val = mal_val; flush_former = mal_former;
            flush_target = exp_tval;
            has_arch_mal = 1; mal_from_xtvec = 0;
            @(posedge clock); #1;
          end else begin
            mal_flag = cur_flag; mal_val = cur_val; mal_former = 1'b1;
            exp_tval = {32'hE000_0000 + tx[31:0], rng};
            tpc_valid = 1; tpc_pc = exp_tval; tpc_ipf = 1;
            has_arch_mal = 1; mal_from_xtvec = 1;
            @(posedge clock); #1;
          end
        end else if (!mal_from_xtvec) begin
          int act = (rng >> 4) % 4;
          if (act == 0) begin
            // Older jump produces backend fault -> supersedes pending mal
            if (!(mal_flag == cur_flag && mal_val == cur_val && mal_former == 1'b1)) begin
              mal_flag = cur_flag; mal_val = cur_val; mal_former = 1'b1;
              exp_tval = {32'hD000_0000 + tx[31:0], rng};
              flush_valid = 1; flush_level = 0; flush_iaf = 1;
              flush_flag = mal_flag; flush_val = mal_val; flush_former = mal_former;
              flush_target = exp_tval;
              @(posedge clock); #1;
            end
          end else if (act == 1) begin
            // Older branch mispredict OR same-slot interrupt flushItself kills the speculative jump!
            bit same_slot = ((rng >> 12) & 1) ? 1'b1 : 1'b0;
            if (same_slot || (mal_flag == cur_flag && mal_val == cur_val && mal_former == 1'b1)) begin
              // flushItself right at mal slot!
              flush_valid = 1; flush_level = 1;
              flush_flag = mal_flag; flush_val = mal_val; flush_former = mal_former;
              cur_flag = mal_flag; cur_val = mal_val;
              has_arch_mal = 0;
              @(posedge clock); #1;
            end else begin
              // older flushAfter at cur (which is strictly before mal)
              flush_valid = 1; flush_level = 0;
              flush_flag = cur_flag; flush_val = cur_val; flush_former = 1'b1;
              has_arch_mal = 0;
              @(posedge clock); #1;
            end
          end else begin
            // Jump retires normally! Faulting target instruction I_mal at mal + 1 traps (T2 flush -> T3 clear)
            logic [7:0] next_v = (mal_val == 8'd159) ? 8'd0 : (mal_val + 8'd1);
            bit next_f = (mal_val == 8'd159) ? ~mal_flag : mal_flag;
            // T2: flushItself at R_mal = next
            flush_valid = 1; flush_level = 1;
            flush_flag = next_f; flush_val = next_v; flush_former = 1'b1;
            @(posedge clock); #1;
            // T3: io_clear = 1, check io_tval & assert(valid)!
            clear_inputs();
            io_clear = 1;
            #1;
            if (!orig_assert_ok) orig_assert_errs++;
            if (orig_tval !== exp_tval) orig_tval_errs++;
            if (!naive_assert_ok) naive_assert_errs++;
            if (naive_tval !== exp_tval) naive_tval_errs++;
            if (!cert_assert_ok) cert_assert_errs++;
            if (cert_tval !== exp_tval) cert_tval_errs++;
            @(posedge clock); #1;
            cur_flag = next_f; cur_val = next_v;
            has_arch_mal = 0;
          end
        end else begin
          // mal_from_xtvec: faulting fetch from xtvec enqueued at R0 = (mal_flag, mal_val, 1) traps! (T2 flush -> T3 clear)
          flush_valid = 1; flush_level = 1;
          flush_flag = mal_flag; flush_val = mal_val; flush_former = 1'b1;
          @(posedge clock); #1;

          clear_inputs();
          io_clear = 1;
          #1;
          if (!orig_assert_ok) orig_assert_errs++;
          if (orig_tval !== exp_tval) orig_tval_errs++;
          if (!naive_assert_ok) naive_assert_errs++;
          if (naive_tval !== exp_tval) naive_tval_errs++;
          if (!cert_assert_ok) cert_assert_errs++;
          if (cert_tval !== exp_tval) cert_tval_errs++;
          @(posedge clock); #1;
          has_arch_mal = 0; mal_from_xtvec = 0;
        end
      end
    end

    $display("=====================================================================");
    $display("[200,000-Tx Fuzz Summary]");
    $display("  ORIG  (Upstream HEAD) : tval_mismatches=%0d  assert_failures=%0d", orig_tval_errs, orig_assert_errs);
    $display("  NAIVE (needFlush only): tval_mismatches=%0d  assert_failures=%0d", naive_tval_errs, naive_assert_errs);
    $display("  FIX   (fromTargetPc)  : tval_mismatches=%0d  assert_failures=%0d", cert_tval_errs, cert_assert_errs);
    $display("=====================================================================");
    if (orig_tval_errs == 0 || naive_assert_errs == 0 || cert_tval_errs != 0 || cert_assert_errs != 0) begin
      $fatal(1, "Unexpected differential verification outcome!");
    end
    $finish;
  end
endmodule
