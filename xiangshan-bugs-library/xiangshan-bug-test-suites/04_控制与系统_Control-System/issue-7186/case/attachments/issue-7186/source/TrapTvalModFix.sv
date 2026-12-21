module TrapTvalModFix(
  input         clock,
  input         reset,
  input         io_fromCtrlBlock_flush_valid,
  input         io_fromCtrlBlock_flush_bits_level,
  input         io_fromCtrlBlock_flush_bits_backendIGPF,
  input         io_fromCtrlBlock_flush_bits_backendIPF,
  input         io_fromCtrlBlock_flush_bits_backendIAF,
  input         io_fromCtrlBlock_flush_bits_robIdx_flag,
  input  [7:0]  io_fromCtrlBlock_flush_bits_robIdx_value,
  input         io_fromCtrlBlock_flush_bits_robIdx_isFormer,
  input  [63:0] io_fromCtrlBlock_flush_bits_fullTarget,
  input         io_fromCtrlBlock_robDeqPtr_flag,
  input  [7:0]  io_fromCtrlBlock_robDeqPtr_value,
  input         io_fromCtrlBlock_robDeqPtr_isFormer,
  input         io_targetPc_valid,
  input  [63:0] io_targetPc_bits_pc,
  input         io_targetPc_bits_raiseIPF,
  input         io_targetPc_bits_raiseIAF,
  input         io_targetPc_bits_raiseIGPF,
  input         io_clear,
  output [63:0] io_tval,
  output        io_assert_valid_ok
);
  reg         valid;
  reg         fromTargetPc;
  reg  [63:0] tval;
  reg         robIdx_flag;
  reg  [7:0]  robIdx_value;
  reg         robIdx_isFormer;

  wire hasBackendFault =
    io_fromCtrlBlock_flush_bits_backendIGPF | io_fromCtrlBlock_flush_bits_backendIPF | io_fromCtrlBlock_flush_bits_backendIAF;
  wire updateFromFlush = io_fromCtrlBlock_flush_valid & hasBackendFault;
  wire clearFromFlush  = io_fromCtrlBlock_flush_valid & ~hasBackendFault;
  wire targetRaiseFault =
    io_targetPc_valid & (io_targetPc_bits_raiseIPF | io_targetPc_bits_raiseIAF | io_targetPc_bits_raiseIGPF);

  wire isSameSlot =
    (io_fromCtrlBlock_flush_bits_robIdx_flag == robIdx_flag) &
    (io_fromCtrlBlock_flush_bits_robIdx_value == robIdx_value) &
    (io_fromCtrlBlock_flush_bits_robIdx_isFormer == robIdx_isFormer);

  wire flushIsBefore =
    (io_fromCtrlBlock_flush_bits_robIdx_flag ^ robIdx_flag ^ (io_fromCtrlBlock_flush_bits_robIdx_value < robIdx_value)) |
    ((io_fromCtrlBlock_flush_bits_robIdx_flag == robIdx_flag) &
     (io_fromCtrlBlock_flush_bits_robIdx_value == robIdx_value) &
     io_fromCtrlBlock_flush_bits_robIdx_isFormer & ~robIdx_isFormer);

  wire shouldClearOnFlush = fromTargetPc ? flushIsBefore : (flushIsBefore | (io_fromCtrlBlock_flush_bits_level & isSameSlot));

  always @(posedge clock or posedge reset) begin
    if (reset) begin
      valid <= 1'h0;
      fromTargetPc <= 1'h0;
    end else if (targetRaiseFault) begin
      valid <= 1'h1;
      fromTargetPc <= 1'h1;
    end else if (valid) begin
      if (updateFromFlush & flushIsBefore) begin
        valid <= 1'h1;
        fromTargetPc <= 1'h0;
      end else if ((clearFromFlush & shouldClearOnFlush) | io_clear) begin
        valid <= 1'h0;
        fromTargetPc <= 1'h0;
      end
    end else if (updateFromFlush) begin
      valid <= 1'h1;
      fromTargetPc <= 1'h0;
    end
  end

  always @(posedge clock) begin
    if (targetRaiseFault) begin
      tval <= io_targetPc_bits_pc;
      robIdx_flag <= io_fromCtrlBlock_robDeqPtr_flag;
      robIdx_value <= io_fromCtrlBlock_robDeqPtr_value;
      robIdx_isFormer <= io_fromCtrlBlock_robDeqPtr_isFormer;
    end else if ((~valid | flushIsBefore) & updateFromFlush) begin
      tval <= io_fromCtrlBlock_flush_bits_fullTarget;
      robIdx_flag <= io_fromCtrlBlock_flush_bits_robIdx_flag;
      robIdx_value <= io_fromCtrlBlock_flush_bits_robIdx_value;
      robIdx_isFormer <= io_fromCtrlBlock_flush_bits_robIdx_isFormer;
    end
  end

  assign io_tval = tval;
  assign io_assert_valid_ok = ~(io_clear & ~reset & ~valid);
endmodule
