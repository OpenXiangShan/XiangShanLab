module tb;
  logic  clock;
  logic  reset;
  logic [5:0] io_hartId;
  logic [49:0] io_rdataDataEntries_0_vaddr;
  logic [35:0] io_rdataDataEntries_0_paddrHigh;
  logic [15:0] io_rdataDataEntries_0_byteMask;
  logic [127:0] io_rdataDataEntries_0_data;
  logic [2:0] io_rdataDataEntries_0_memoryType;
  logic [1:0] io_rdataDataEntries_0_cboType;
  logic  io_rdataDataEntries_0_prefetch;
  logic  io_rdataDataEntries_0_isHyper;
  logic [47:0] io_rdataDataEntries_0_debugPaddr;
  logic [49:0] io_rdataDataEntries_0_debugVaddr;
  logic [5:0] io_rdataDataEntries_0_debugVecUnalignedOffset;
  logic [35:0] io_rdataDataEntries_0_debugUop_fuType;
  logic [8:0] io_rdataDataEntries_0_debugUop_fuOpType;
  logic [2:0] io_rdataDataEntries_0_debugUop_vpu_nf;
  logic [1:0] io_rdataDataEntries_0_debugUop_vpu_veew;
  logic [5:0] io_rdataDataEntries_0_debugUop_robIdx_value;
  logic  io_rdataDataEntries_0_debugUop_perfDebugInfo_eliminatedMove;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_renameTime;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_dispatchTime;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_enqRsTime;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_selectTime;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_issueTime;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_runahead_checkpoint_id;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbFirstReqTime;
  logic [63:0] io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbRespTime;
  logic [55:0] io_rdataDataEntries_0_debugUop_debug_seqNum_seqNum;
  logic [7:0] io_rdataDataEntries_0_debugUop_debug_seqNum_uopIdx;
  logic [49:0] io_rdataDataEntries_1_vaddr;
  logic [35:0] io_rdataDataEntries_1_paddrHigh;
  logic [15:0] io_rdataDataEntries_1_byteMask;
  logic [127:0] io_rdataDataEntries_1_data;
  logic [2:0] io_rdataDataEntries_1_memoryType;
  logic [1:0] io_rdataDataEntries_1_cboType;
  logic  io_rdataDataEntries_1_prefetch;
  logic [5:0] io_rdataDataEntries_1_debugVecUnalignedOffset;
  logic [35:0] io_rdataDataEntries_1_debugUop_fuType;
  logic [8:0] io_rdataDataEntries_1_debugUop_fuOpType;
  logic [2:0] io_rdataDataEntries_1_debugUop_vpu_nf;
  logic [1:0] io_rdataDataEntries_1_debugUop_vpu_veew;
  logic [5:0] io_rdataDataEntries_1_debugUop_robIdx_value;
  logic  io_rdataCtrlEntries_0_dataValid;
  logic  io_rdataCtrlEntries_0_addrValid;
  logic  io_rdataCtrlEntries_0_vecInactive;
  logic  io_rdataCtrlEntries_0_cross16Byte;
  logic  io_rdataCtrlEntries_0_hasException;
  logic  io_rdataCtrlEntries_0_committed;
  logic  io_rdataCtrlEntries_0_isCbo;
  logic  io_rdataCtrlEntries_0_unalignWithin16Byte;
  logic  io_rdataCtrlEntries_1_dataValid;
  logic  io_rdataCtrlEntries_1_addrValid;
  logic  io_rdataCtrlEntries_1_vecInactive;
  logic  io_rdataCtrlEntries_1_cross16Byte;
  logic  io_rdataCtrlEntries_1_committed;
  logic  io_rdataCtrlEntries_1_isCbo;
  logic  io_rdataCtrlEntries_1_unalignWithin16Byte;
  logic  io_deqCtrlEntries_0_dataValid;
  logic  io_deqCtrlEntries_0_addrValid;
  logic  io_deqCtrlEntries_0_waitStoreS2;
  logic  io_deqCtrlEntries_0_vecInactive;
  logic  io_deqCtrlEntries_0_cross16Byte;
  logic  io_deqCtrlEntries_0_hasException;
  logic  io_deqCtrlEntries_0_committed;
  logic  io_deqCtrlEntries_0_handleFinish;
  logic  io_deqCtrlEntries_0_isCbo;
  logic  io_deqCtrlEntries_0_unalignWithin16Byte;
  logic  io_deqCtrlEntries_1_dataValid;
  logic  io_deqCtrlEntries_1_addrValid;
  logic  io_deqCtrlEntries_1_waitStoreS2;
  logic  io_deqCtrlEntries_1_vecInactive;
  logic  io_deqCtrlEntries_1_cross16Byte;
  logic  io_deqCtrlEntries_1_hasException;
  logic  io_deqCtrlEntries_1_committed;
  logic  io_deqCtrlEntries_1_handleFinish;
  logic  io_deqCtrlEntries_1_isCbo;
  logic  io_deqCtrlEntries_1_unalignWithin16Byte;
  logic [49:0] io_deqDataEntries_0_vaddr;
  logic [35:0] io_deqDataEntries_0_paddrHigh;
  logic [1:0] io_deqDataEntries_0_cboType;
  logic  io_toUncacheBuffer_req_ready;
  logic  io_toUncacheBuffer_req_valid;
  logic  io_toUncacheBuffer_req_bits_robIdx_flag;
  logic [5:0] io_toUncacheBuffer_req_bits_robIdx_value;
  logic [47:0] io_toUncacheBuffer_req_bits_addr;
  logic [49:0] io_toUncacheBuffer_req_bits_vaddr;
  logic [63:0] io_toUncacheBuffer_req_bits_data;
  logic [7:0] io_toUncacheBuffer_req_bits_mask;
  logic [6:0] io_toUncacheBuffer_req_bits_id;
  logic  io_toUncacheBuffer_req_bits_nc;
  logic  io_toUncacheBuffer_req_bits_memBackTypeMM;
  logic  io_toUncacheBuffer_idResp_valid;
  logic [6:0] io_toUncacheBuffer_idResp_bits_mid;
  logic  io_toUncacheBuffer_idResp_bits_is2lq;
  logic  io_toUncacheBuffer_idResp_bits_nc;
  logic  io_toUncacheBuffer_resp_valid;
  logic  io_toDCache_req_ready;
  logic  io_toDCache_req_valid;
  logic [2:0] io_toDCache_req_bits_opcode;
  logic [63:0] io_toDCache_req_bits_address;
  logic  io_toDCache_resp_ready;
  logic  io_toDCache_resp_valid;
  logic  io_toDCache_resp_bits_denied;
  logic  io_toDCache_resp_bits_corrupt;
  logic  io_toRob_mmioBusy;
  logic  io_writeToSbuffer_req_0_ready;
  logic  io_writeToSbuffer_req_0_valid;
  logic [49:0] io_writeToSbuffer_req_0_bits_vaddr;
  logic [127:0] io_writeToSbuffer_req_0_bits_data;
  logic [15:0] io_writeToSbuffer_req_0_bits_mask;
  logic [47:0] io_writeToSbuffer_req_0_bits_addr;
  logic  io_writeToSbuffer_req_0_bits_wline;
  logic  io_writeToSbuffer_req_0_bits_vecValid;
  logic  io_writeToSbuffer_req_1_ready;
  logic  io_writeToSbuffer_req_1_valid;
  logic [49:0] io_writeToSbuffer_req_1_bits_vaddr;
  logic [127:0] io_writeToSbuffer_req_1_bits_data;
  logic [15:0] io_writeToSbuffer_req_1_bits_mask;
  logic [47:0] io_writeToSbuffer_req_1_bits_addr;
  logic  io_writeToSbuffer_req_1_bits_wline;
  logic  io_writeToSbuffer_req_1_bits_vecValid;
  logic  io_writeBack_ready;
  logic  io_writeBack_valid;
  logic  io_writeBack_bits_robIdx_flag;
  logic [5:0] io_writeBack_bits_robIdx_value;
  logic  io_writeBack_bits_exceptionVec_19;
  logic  io_writeBack_bits_exceptionVec_7;
  logic  io_writeBack_bits_sqIdx_first_flag;
  logic  io_writeBack_bits_sqIdx_second_flag;
  logic [5:0] io_writeBack_bits_sqIdx_value;
  logic  io_writeBack_bits_debugInfo_isMMIO;
  logic  io_writeBack_bits_debugInfo_isNCIO;
  logic [47:0] io_writeBack_bits_debugInfo_paddr;
  logic [49:0] io_writeBack_bits_debugInfo_vaddr;
  logic  io_writeBack_bits_debugInfo_perfDebugInfo_eliminatedMove;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_renameTime;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_dispatchTime;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_enqRsTime;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_selectTime;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_issueTime;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_runahead_checkpoint_id;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_tlbFirstReqTime;
  logic [63:0] io_writeBack_bits_debugInfo_perfDebugInfo_tlbRespTime;
  logic [55:0] io_writeBack_bits_debugInfo_debug_seqNum_seqNum;
  logic [7:0] io_writeBack_bits_debugInfo_debug_seqNum_uopIdx;
  logic  io_exceptionInfo_valid;
  logic  io_exceptionInfo_bits_robIdx_flag;
  logic [5:0] io_exceptionInfo_bits_robIdx_value;
  logic  io_exceptionInfo_bits_exceptionVec_19;
  logic  io_exceptionInfo_bits_exceptionVec_7;
  logic [63:0] io_exceptionInfo_bits_vaddr;
  logic  io_exceptionInfo_bits_isHyper;
  logic  io_sbufferCtrl_req_flush;
  logic  io_sbufferCtrl_req_forceWrite;
  logic  io_sbufferCtrl_req_physicalStoreQueueFull;
  logic  io_sbufferCtrl_resp_empty;
  logic  io_deqPtrExtNext_0_first_flag;
  logic  io_deqPtrExtNext_0_second_flag;
  logic [5:0] io_deqPtrExtNext_0_value;
  logic  io_deqPtrExtNext_1_first_flag;
  logic  io_deqPtrExtNext_1_second_flag;
  logic [5:0] io_deqPtrExtNext_1_value;
  logic [1:0] io_rdataPtrMoveCnt;
  logic [1:0] io_sqDeqCnt;
  logic  io_rdataPtrExt_0_first_flag;
  logic  io_rdataPtrExt_0_second_flag;
  logic [5:0] io_rdataPtrExt_0_value;
  logic  io_deqPtrExt_0_first_flag;
  logic  io_deqPtrExt_0_second_flag;
  logic [5:0] io_deqPtrExt_0_value;
  logic  io_deqPtrExt_1_first_flag;
  logic  io_deqPtrExt_1_second_flag;
  logic [5:0] io_deqPtrExt_1_value;
  logic [6:0] io_validCnt;
  logic  io_fromVirtualStoreQueue_headRobIdx_flag;
  logic [5:0] io_fromVirtualStoreQueue_headRobIdx_value;
  logic  io_fromUnalignQueue_ready;
  logic  io_fromUnalignQueue_valid;
  logic [47:0] io_fromUnalignQueue_bits_paddr;
  logic  io_fromUnalignQueue_bits_sqIdx_first_flag;
  logic  io_fromUnalignQueue_bits_sqIdx_second_flag;
  logic [5:0] io_fromUnalignQueue_bits_sqIdx_value;
  logic [35:0] io_diffStore_diffInfo_0_uop_fuType;
  logic [8:0] io_diffStore_diffInfo_0_uop_fuOpType;
  logic [2:0] io_diffStore_diffInfo_0_uop_vpu_nf;
  logic [1:0] io_diffStore_diffInfo_0_uop_vpu_veew;
  logic [5:0] io_diffStore_diffInfo_0_uop_robIdx_value;
  logic [5:0] io_diffStore_diffInfo_0_offset;
  logic [35:0] io_diffStore_diffInfo_1_uop_fuType;
  logic [8:0] io_diffStore_diffInfo_1_uop_fuOpType;
  logic [2:0] io_diffStore_diffInfo_1_uop_vpu_nf;
  logic [1:0] io_diffStore_diffInfo_1_uop_vpu_veew;
  logic [5:0] io_diffStore_diffInfo_1_uop_robIdx_value;
  logic [5:0] io_diffStore_diffInfo_1_offset;
  logic  io_diffStore_cacheableStore_0_valid;
  logic [127:0] io_diffStore_cacheableStore_0_bits_data;
  logic [15:0] io_diffStore_cacheableStore_0_bits_mask;
  logic [47:0] io_diffStore_cacheableStore_0_bits_addr;
  logic  io_diffStore_cacheableStore_0_bits_wline;
  logic  io_diffStore_cacheableStore_0_bits_vecValid;
  logic  io_diffStore_cacheableStore_0_bits_diffIsHighPart;
  logic  io_diffStore_cacheableStore_1_valid;
  logic [127:0] io_diffStore_cacheableStore_1_bits_data;
  logic [15:0] io_diffStore_cacheableStore_1_bits_mask;
  logic [47:0] io_diffStore_cacheableStore_1_bits_addr;
  logic  io_diffStore_cacheableStore_1_bits_wline;
  logic  io_diffStore_cacheableStore_1_bits_vecValid;
  logic  io_diffStore_cacheableStore_1_bits_diffIsHighPart;
  logic  io_diffStore_ncStore_valid;
  logic [47:0] io_diffStore_ncStore_bits_addr;
  logic [63:0] io_diffStore_ncStore_bits_data;
  logic [7:0] io_diffStore_ncStore_bits_mask;
  logic  io_diffStore_ncStore_bits_memBackTypeMM;
  logic  io_perfMmioBusy;
  logic [72:0] gatewayIn_packed_45_bore;
  DeqModule dut (
    .clock(clock),
    .reset(reset),
    .io_hartId(io_hartId),
    .io_rdataDataEntries_0_vaddr(io_rdataDataEntries_0_vaddr),
    .io_rdataDataEntries_0_paddrHigh(io_rdataDataEntries_0_paddrHigh),
    .io_rdataDataEntries_0_byteMask(io_rdataDataEntries_0_byteMask),
    .io_rdataDataEntries_0_data(io_rdataDataEntries_0_data),
    .io_rdataDataEntries_0_memoryType(io_rdataDataEntries_0_memoryType),
    .io_rdataDataEntries_0_cboType(io_rdataDataEntries_0_cboType),
    .io_rdataDataEntries_0_prefetch(io_rdataDataEntries_0_prefetch),
    .io_rdataDataEntries_0_isHyper(io_rdataDataEntries_0_isHyper),
    .io_rdataDataEntries_0_debugPaddr(io_rdataDataEntries_0_debugPaddr),
    .io_rdataDataEntries_0_debugVaddr(io_rdataDataEntries_0_debugVaddr),
    .io_rdataDataEntries_0_debugVecUnalignedOffset(io_rdataDataEntries_0_debugVecUnalignedOffset),
    .io_rdataDataEntries_0_debugUop_fuType(io_rdataDataEntries_0_debugUop_fuType),
    .io_rdataDataEntries_0_debugUop_fuOpType(io_rdataDataEntries_0_debugUop_fuOpType),
    .io_rdataDataEntries_0_debugUop_vpu_nf(io_rdataDataEntries_0_debugUop_vpu_nf),
    .io_rdataDataEntries_0_debugUop_vpu_veew(io_rdataDataEntries_0_debugUop_vpu_veew),
    .io_rdataDataEntries_0_debugUop_robIdx_value(io_rdataDataEntries_0_debugUop_robIdx_value),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_eliminatedMove(io_rdataDataEntries_0_debugUop_perfDebugInfo_eliminatedMove),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_renameTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_renameTime),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_dispatchTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_dispatchTime),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_enqRsTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_enqRsTime),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_selectTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_selectTime),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_issueTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_issueTime),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_runahead_checkpoint_id(io_rdataDataEntries_0_debugUop_perfDebugInfo_runahead_checkpoint_id),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbFirstReqTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbFirstReqTime),
    .io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbRespTime(io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbRespTime),
    .io_rdataDataEntries_0_debugUop_debug_seqNum_seqNum(io_rdataDataEntries_0_debugUop_debug_seqNum_seqNum),
    .io_rdataDataEntries_0_debugUop_debug_seqNum_uopIdx(io_rdataDataEntries_0_debugUop_debug_seqNum_uopIdx),
    .io_rdataDataEntries_1_vaddr(io_rdataDataEntries_1_vaddr),
    .io_rdataDataEntries_1_paddrHigh(io_rdataDataEntries_1_paddrHigh),
    .io_rdataDataEntries_1_byteMask(io_rdataDataEntries_1_byteMask),
    .io_rdataDataEntries_1_data(io_rdataDataEntries_1_data),
    .io_rdataDataEntries_1_memoryType(io_rdataDataEntries_1_memoryType),
    .io_rdataDataEntries_1_cboType(io_rdataDataEntries_1_cboType),
    .io_rdataDataEntries_1_prefetch(io_rdataDataEntries_1_prefetch),
    .io_rdataDataEntries_1_debugVecUnalignedOffset(io_rdataDataEntries_1_debugVecUnalignedOffset),
    .io_rdataDataEntries_1_debugUop_fuType(io_rdataDataEntries_1_debugUop_fuType),
    .io_rdataDataEntries_1_debugUop_fuOpType(io_rdataDataEntries_1_debugUop_fuOpType),
    .io_rdataDataEntries_1_debugUop_vpu_nf(io_rdataDataEntries_1_debugUop_vpu_nf),
    .io_rdataDataEntries_1_debugUop_vpu_veew(io_rdataDataEntries_1_debugUop_vpu_veew),
    .io_rdataDataEntries_1_debugUop_robIdx_value(io_rdataDataEntries_1_debugUop_robIdx_value),
    .io_rdataCtrlEntries_0_dataValid(io_rdataCtrlEntries_0_dataValid),
    .io_rdataCtrlEntries_0_addrValid(io_rdataCtrlEntries_0_addrValid),
    .io_rdataCtrlEntries_0_vecInactive(io_rdataCtrlEntries_0_vecInactive),
    .io_rdataCtrlEntries_0_cross16Byte(io_rdataCtrlEntries_0_cross16Byte),
    .io_rdataCtrlEntries_0_hasException(io_rdataCtrlEntries_0_hasException),
    .io_rdataCtrlEntries_0_committed(io_rdataCtrlEntries_0_committed),
    .io_rdataCtrlEntries_0_isCbo(io_rdataCtrlEntries_0_isCbo),
    .io_rdataCtrlEntries_0_unalignWithin16Byte(io_rdataCtrlEntries_0_unalignWithin16Byte),
    .io_rdataCtrlEntries_1_dataValid(io_rdataCtrlEntries_1_dataValid),
    .io_rdataCtrlEntries_1_addrValid(io_rdataCtrlEntries_1_addrValid),
    .io_rdataCtrlEntries_1_vecInactive(io_rdataCtrlEntries_1_vecInactive),
    .io_rdataCtrlEntries_1_cross16Byte(io_rdataCtrlEntries_1_cross16Byte),
    .io_rdataCtrlEntries_1_committed(io_rdataCtrlEntries_1_committed),
    .io_rdataCtrlEntries_1_isCbo(io_rdataCtrlEntries_1_isCbo),
    .io_rdataCtrlEntries_1_unalignWithin16Byte(io_rdataCtrlEntries_1_unalignWithin16Byte),
    .io_deqCtrlEntries_0_dataValid(io_deqCtrlEntries_0_dataValid),
    .io_deqCtrlEntries_0_addrValid(io_deqCtrlEntries_0_addrValid),
    .io_deqCtrlEntries_0_waitStoreS2(io_deqCtrlEntries_0_waitStoreS2),
    .io_deqCtrlEntries_0_vecInactive(io_deqCtrlEntries_0_vecInactive),
    .io_deqCtrlEntries_0_cross16Byte(io_deqCtrlEntries_0_cross16Byte),
    .io_deqCtrlEntries_0_hasException(io_deqCtrlEntries_0_hasException),
    .io_deqCtrlEntries_0_committed(io_deqCtrlEntries_0_committed),
    .io_deqCtrlEntries_0_handleFinish(io_deqCtrlEntries_0_handleFinish),
    .io_deqCtrlEntries_0_isCbo(io_deqCtrlEntries_0_isCbo),
    .io_deqCtrlEntries_0_unalignWithin16Byte(io_deqCtrlEntries_0_unalignWithin16Byte),
    .io_deqCtrlEntries_1_dataValid(io_deqCtrlEntries_1_dataValid),
    .io_deqCtrlEntries_1_addrValid(io_deqCtrlEntries_1_addrValid),
    .io_deqCtrlEntries_1_waitStoreS2(io_deqCtrlEntries_1_waitStoreS2),
    .io_deqCtrlEntries_1_vecInactive(io_deqCtrlEntries_1_vecInactive),
    .io_deqCtrlEntries_1_cross16Byte(io_deqCtrlEntries_1_cross16Byte),
    .io_deqCtrlEntries_1_hasException(io_deqCtrlEntries_1_hasException),
    .io_deqCtrlEntries_1_committed(io_deqCtrlEntries_1_committed),
    .io_deqCtrlEntries_1_handleFinish(io_deqCtrlEntries_1_handleFinish),
    .io_deqCtrlEntries_1_isCbo(io_deqCtrlEntries_1_isCbo),
    .io_deqCtrlEntries_1_unalignWithin16Byte(io_deqCtrlEntries_1_unalignWithin16Byte),
    .io_deqDataEntries_0_vaddr(io_deqDataEntries_0_vaddr),
    .io_deqDataEntries_0_paddrHigh(io_deqDataEntries_0_paddrHigh),
    .io_deqDataEntries_0_cboType(io_deqDataEntries_0_cboType),
    .io_toUncacheBuffer_req_ready(io_toUncacheBuffer_req_ready),
    .io_toUncacheBuffer_req_valid(io_toUncacheBuffer_req_valid),
    .io_toUncacheBuffer_req_bits_robIdx_flag(io_toUncacheBuffer_req_bits_robIdx_flag),
    .io_toUncacheBuffer_req_bits_robIdx_value(io_toUncacheBuffer_req_bits_robIdx_value),
    .io_toUncacheBuffer_req_bits_addr(io_toUncacheBuffer_req_bits_addr),
    .io_toUncacheBuffer_req_bits_vaddr(io_toUncacheBuffer_req_bits_vaddr),
    .io_toUncacheBuffer_req_bits_data(io_toUncacheBuffer_req_bits_data),
    .io_toUncacheBuffer_req_bits_mask(io_toUncacheBuffer_req_bits_mask),
    .io_toUncacheBuffer_req_bits_id(io_toUncacheBuffer_req_bits_id),
    .io_toUncacheBuffer_req_bits_nc(io_toUncacheBuffer_req_bits_nc),
    .io_toUncacheBuffer_req_bits_memBackTypeMM(io_toUncacheBuffer_req_bits_memBackTypeMM),
    .io_toUncacheBuffer_idResp_valid(io_toUncacheBuffer_idResp_valid),
    .io_toUncacheBuffer_idResp_bits_mid(io_toUncacheBuffer_idResp_bits_mid),
    .io_toUncacheBuffer_idResp_bits_is2lq(io_toUncacheBuffer_idResp_bits_is2lq),
    .io_toUncacheBuffer_idResp_bits_nc(io_toUncacheBuffer_idResp_bits_nc),
    .io_toUncacheBuffer_resp_valid(io_toUncacheBuffer_resp_valid),
    .io_toDCache_req_ready(io_toDCache_req_ready),
    .io_toDCache_req_valid(io_toDCache_req_valid),
    .io_toDCache_req_bits_opcode(io_toDCache_req_bits_opcode),
    .io_toDCache_req_bits_address(io_toDCache_req_bits_address),
    .io_toDCache_resp_ready(io_toDCache_resp_ready),
    .io_toDCache_resp_valid(io_toDCache_resp_valid),
    .io_toDCache_resp_bits_denied(io_toDCache_resp_bits_denied),
    .io_toDCache_resp_bits_corrupt(io_toDCache_resp_bits_corrupt),
    .io_toRob_mmioBusy(io_toRob_mmioBusy),
    .io_writeToSbuffer_req_0_ready(io_writeToSbuffer_req_0_ready),
    .io_writeToSbuffer_req_0_valid(io_writeToSbuffer_req_0_valid),
    .io_writeToSbuffer_req_0_bits_vaddr(io_writeToSbuffer_req_0_bits_vaddr),
    .io_writeToSbuffer_req_0_bits_data(io_writeToSbuffer_req_0_bits_data),
    .io_writeToSbuffer_req_0_bits_mask(io_writeToSbuffer_req_0_bits_mask),
    .io_writeToSbuffer_req_0_bits_addr(io_writeToSbuffer_req_0_bits_addr),
    .io_writeToSbuffer_req_0_bits_wline(io_writeToSbuffer_req_0_bits_wline),
    .io_writeToSbuffer_req_0_bits_vecValid(io_writeToSbuffer_req_0_bits_vecValid),
    .io_writeToSbuffer_req_1_ready(io_writeToSbuffer_req_1_ready),
    .io_writeToSbuffer_req_1_valid(io_writeToSbuffer_req_1_valid),
    .io_writeToSbuffer_req_1_bits_vaddr(io_writeToSbuffer_req_1_bits_vaddr),
    .io_writeToSbuffer_req_1_bits_data(io_writeToSbuffer_req_1_bits_data),
    .io_writeToSbuffer_req_1_bits_mask(io_writeToSbuffer_req_1_bits_mask),
    .io_writeToSbuffer_req_1_bits_addr(io_writeToSbuffer_req_1_bits_addr),
    .io_writeToSbuffer_req_1_bits_wline(io_writeToSbuffer_req_1_bits_wline),
    .io_writeToSbuffer_req_1_bits_vecValid(io_writeToSbuffer_req_1_bits_vecValid),
    .io_writeBack_ready(io_writeBack_ready),
    .io_writeBack_valid(io_writeBack_valid),
    .io_writeBack_bits_robIdx_flag(io_writeBack_bits_robIdx_flag),
    .io_writeBack_bits_robIdx_value(io_writeBack_bits_robIdx_value),
    .io_writeBack_bits_exceptionVec_19(io_writeBack_bits_exceptionVec_19),
    .io_writeBack_bits_exceptionVec_7(io_writeBack_bits_exceptionVec_7),
    .io_writeBack_bits_sqIdx_first_flag(io_writeBack_bits_sqIdx_first_flag),
    .io_writeBack_bits_sqIdx_second_flag(io_writeBack_bits_sqIdx_second_flag),
    .io_writeBack_bits_sqIdx_value(io_writeBack_bits_sqIdx_value),
    .io_writeBack_bits_debugInfo_isMMIO(io_writeBack_bits_debugInfo_isMMIO),
    .io_writeBack_bits_debugInfo_isNCIO(io_writeBack_bits_debugInfo_isNCIO),
    .io_writeBack_bits_debugInfo_paddr(io_writeBack_bits_debugInfo_paddr),
    .io_writeBack_bits_debugInfo_vaddr(io_writeBack_bits_debugInfo_vaddr),
    .io_writeBack_bits_debugInfo_perfDebugInfo_eliminatedMove(io_writeBack_bits_debugInfo_perfDebugInfo_eliminatedMove),
    .io_writeBack_bits_debugInfo_perfDebugInfo_renameTime(io_writeBack_bits_debugInfo_perfDebugInfo_renameTime),
    .io_writeBack_bits_debugInfo_perfDebugInfo_dispatchTime(io_writeBack_bits_debugInfo_perfDebugInfo_dispatchTime),
    .io_writeBack_bits_debugInfo_perfDebugInfo_enqRsTime(io_writeBack_bits_debugInfo_perfDebugInfo_enqRsTime),
    .io_writeBack_bits_debugInfo_perfDebugInfo_selectTime(io_writeBack_bits_debugInfo_perfDebugInfo_selectTime),
    .io_writeBack_bits_debugInfo_perfDebugInfo_issueTime(io_writeBack_bits_debugInfo_perfDebugInfo_issueTime),
    .io_writeBack_bits_debugInfo_perfDebugInfo_runahead_checkpoint_id(io_writeBack_bits_debugInfo_perfDebugInfo_runahead_checkpoint_id),
    .io_writeBack_bits_debugInfo_perfDebugInfo_tlbFirstReqTime(io_writeBack_bits_debugInfo_perfDebugInfo_tlbFirstReqTime),
    .io_writeBack_bits_debugInfo_perfDebugInfo_tlbRespTime(io_writeBack_bits_debugInfo_perfDebugInfo_tlbRespTime),
    .io_writeBack_bits_debugInfo_debug_seqNum_seqNum(io_writeBack_bits_debugInfo_debug_seqNum_seqNum),
    .io_writeBack_bits_debugInfo_debug_seqNum_uopIdx(io_writeBack_bits_debugInfo_debug_seqNum_uopIdx),
    .io_exceptionInfo_valid(io_exceptionInfo_valid),
    .io_exceptionInfo_bits_robIdx_flag(io_exceptionInfo_bits_robIdx_flag),
    .io_exceptionInfo_bits_robIdx_value(io_exceptionInfo_bits_robIdx_value),
    .io_exceptionInfo_bits_exceptionVec_19(io_exceptionInfo_bits_exceptionVec_19),
    .io_exceptionInfo_bits_exceptionVec_7(io_exceptionInfo_bits_exceptionVec_7),
    .io_exceptionInfo_bits_vaddr(io_exceptionInfo_bits_vaddr),
    .io_exceptionInfo_bits_isHyper(io_exceptionInfo_bits_isHyper),
    .io_sbufferCtrl_req_flush(io_sbufferCtrl_req_flush),
    .io_sbufferCtrl_req_forceWrite(io_sbufferCtrl_req_forceWrite),
    .io_sbufferCtrl_req_physicalStoreQueueFull(io_sbufferCtrl_req_physicalStoreQueueFull),
    .io_sbufferCtrl_resp_empty(io_sbufferCtrl_resp_empty),
    .io_deqPtrExtNext_0_first_flag(io_deqPtrExtNext_0_first_flag),
    .io_deqPtrExtNext_0_second_flag(io_deqPtrExtNext_0_second_flag),
    .io_deqPtrExtNext_0_value(io_deqPtrExtNext_0_value),
    .io_deqPtrExtNext_1_first_flag(io_deqPtrExtNext_1_first_flag),
    .io_deqPtrExtNext_1_second_flag(io_deqPtrExtNext_1_second_flag),
    .io_deqPtrExtNext_1_value(io_deqPtrExtNext_1_value),
    .io_rdataPtrMoveCnt(io_rdataPtrMoveCnt),
    .io_sqDeqCnt(io_sqDeqCnt),
    .io_rdataPtrExt_0_first_flag(io_rdataPtrExt_0_first_flag),
    .io_rdataPtrExt_0_second_flag(io_rdataPtrExt_0_second_flag),
    .io_rdataPtrExt_0_value(io_rdataPtrExt_0_value),
    .io_deqPtrExt_0_first_flag(io_deqPtrExt_0_first_flag),
    .io_deqPtrExt_0_second_flag(io_deqPtrExt_0_second_flag),
    .io_deqPtrExt_0_value(io_deqPtrExt_0_value),
    .io_deqPtrExt_1_first_flag(io_deqPtrExt_1_first_flag),
    .io_deqPtrExt_1_second_flag(io_deqPtrExt_1_second_flag),
    .io_deqPtrExt_1_value(io_deqPtrExt_1_value),
    .io_validCnt(io_validCnt),
    .io_fromVirtualStoreQueue_headRobIdx_flag(io_fromVirtualStoreQueue_headRobIdx_flag),
    .io_fromVirtualStoreQueue_headRobIdx_value(io_fromVirtualStoreQueue_headRobIdx_value),
    .io_fromUnalignQueue_ready(io_fromUnalignQueue_ready),
    .io_fromUnalignQueue_valid(io_fromUnalignQueue_valid),
    .io_fromUnalignQueue_bits_paddr(io_fromUnalignQueue_bits_paddr),
    .io_fromUnalignQueue_bits_sqIdx_first_flag(io_fromUnalignQueue_bits_sqIdx_first_flag),
    .io_fromUnalignQueue_bits_sqIdx_second_flag(io_fromUnalignQueue_bits_sqIdx_second_flag),
    .io_fromUnalignQueue_bits_sqIdx_value(io_fromUnalignQueue_bits_sqIdx_value),
    .io_diffStore_diffInfo_0_uop_fuType(io_diffStore_diffInfo_0_uop_fuType),
    .io_diffStore_diffInfo_0_uop_fuOpType(io_diffStore_diffInfo_0_uop_fuOpType),
    .io_diffStore_diffInfo_0_uop_vpu_nf(io_diffStore_diffInfo_0_uop_vpu_nf),
    .io_diffStore_diffInfo_0_uop_vpu_veew(io_diffStore_diffInfo_0_uop_vpu_veew),
    .io_diffStore_diffInfo_0_uop_robIdx_value(io_diffStore_diffInfo_0_uop_robIdx_value),
    .io_diffStore_diffInfo_0_offset(io_diffStore_diffInfo_0_offset),
    .io_diffStore_diffInfo_1_uop_fuType(io_diffStore_diffInfo_1_uop_fuType),
    .io_diffStore_diffInfo_1_uop_fuOpType(io_diffStore_diffInfo_1_uop_fuOpType),
    .io_diffStore_diffInfo_1_uop_vpu_nf(io_diffStore_diffInfo_1_uop_vpu_nf),
    .io_diffStore_diffInfo_1_uop_vpu_veew(io_diffStore_diffInfo_1_uop_vpu_veew),
    .io_diffStore_diffInfo_1_uop_robIdx_value(io_diffStore_diffInfo_1_uop_robIdx_value),
    .io_diffStore_diffInfo_1_offset(io_diffStore_diffInfo_1_offset),
    .io_diffStore_cacheableStore_0_valid(io_diffStore_cacheableStore_0_valid),
    .io_diffStore_cacheableStore_0_bits_data(io_diffStore_cacheableStore_0_bits_data),
    .io_diffStore_cacheableStore_0_bits_mask(io_diffStore_cacheableStore_0_bits_mask),
    .io_diffStore_cacheableStore_0_bits_addr(io_diffStore_cacheableStore_0_bits_addr),
    .io_diffStore_cacheableStore_0_bits_wline(io_diffStore_cacheableStore_0_bits_wline),
    .io_diffStore_cacheableStore_0_bits_vecValid(io_diffStore_cacheableStore_0_bits_vecValid),
    .io_diffStore_cacheableStore_0_bits_diffIsHighPart(io_diffStore_cacheableStore_0_bits_diffIsHighPart),
    .io_diffStore_cacheableStore_1_valid(io_diffStore_cacheableStore_1_valid),
    .io_diffStore_cacheableStore_1_bits_data(io_diffStore_cacheableStore_1_bits_data),
    .io_diffStore_cacheableStore_1_bits_mask(io_diffStore_cacheableStore_1_bits_mask),
    .io_diffStore_cacheableStore_1_bits_addr(io_diffStore_cacheableStore_1_bits_addr),
    .io_diffStore_cacheableStore_1_bits_wline(io_diffStore_cacheableStore_1_bits_wline),
    .io_diffStore_cacheableStore_1_bits_vecValid(io_diffStore_cacheableStore_1_bits_vecValid),
    .io_diffStore_cacheableStore_1_bits_diffIsHighPart(io_diffStore_cacheableStore_1_bits_diffIsHighPart),
    .io_diffStore_ncStore_valid(io_diffStore_ncStore_valid),
    .io_diffStore_ncStore_bits_addr(io_diffStore_ncStore_bits_addr),
    .io_diffStore_ncStore_bits_data(io_diffStore_ncStore_bits_data),
    .io_diffStore_ncStore_bits_mask(io_diffStore_ncStore_bits_mask),
    .io_diffStore_ncStore_bits_memBackTypeMM(io_diffStore_ncStore_bits_memBackTypeMM),
    .io_perfMmioBusy(io_perfMmioBusy),
    .gatewayIn_packed_45_bore(gatewayIn_packed_45_bore)
  );
  integer committed, inactive, finished, expected, actual, cases;
  always #5 clock=~clock;
  initial begin
    clock=0;
    reset=0;
    io_hartId=0;
    io_rdataDataEntries_0_vaddr=0;
    io_rdataDataEntries_0_paddrHigh=0;
    io_rdataDataEntries_0_byteMask=0;
    io_rdataDataEntries_0_data=0;
    io_rdataDataEntries_0_memoryType=0;
    io_rdataDataEntries_0_cboType=0;
    io_rdataDataEntries_0_prefetch=0;
    io_rdataDataEntries_0_isHyper=0;
    io_rdataDataEntries_0_debugPaddr=0;
    io_rdataDataEntries_0_debugVaddr=0;
    io_rdataDataEntries_0_debugVecUnalignedOffset=0;
    io_rdataDataEntries_0_debugUop_fuType=0;
    io_rdataDataEntries_0_debugUop_fuOpType=0;
    io_rdataDataEntries_0_debugUop_vpu_nf=0;
    io_rdataDataEntries_0_debugUop_vpu_veew=0;
    io_rdataDataEntries_0_debugUop_robIdx_value=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_eliminatedMove=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_renameTime=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_dispatchTime=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_enqRsTime=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_selectTime=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_issueTime=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_runahead_checkpoint_id=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbFirstReqTime=0;
    io_rdataDataEntries_0_debugUop_perfDebugInfo_tlbRespTime=0;
    io_rdataDataEntries_0_debugUop_debug_seqNum_seqNum=0;
    io_rdataDataEntries_0_debugUop_debug_seqNum_uopIdx=0;
    io_rdataDataEntries_1_vaddr=0;
    io_rdataDataEntries_1_paddrHigh=0;
    io_rdataDataEntries_1_byteMask=0;
    io_rdataDataEntries_1_data=0;
    io_rdataDataEntries_1_memoryType=0;
    io_rdataDataEntries_1_cboType=0;
    io_rdataDataEntries_1_prefetch=0;
    io_rdataDataEntries_1_debugVecUnalignedOffset=0;
    io_rdataDataEntries_1_debugUop_fuType=0;
    io_rdataDataEntries_1_debugUop_fuOpType=0;
    io_rdataDataEntries_1_debugUop_vpu_nf=0;
    io_rdataDataEntries_1_debugUop_vpu_veew=0;
    io_rdataDataEntries_1_debugUop_robIdx_value=0;
    io_rdataCtrlEntries_0_dataValid=0;
    io_rdataCtrlEntries_0_addrValid=0;
    io_rdataCtrlEntries_0_vecInactive=0;
    io_rdataCtrlEntries_0_cross16Byte=0;
    io_rdataCtrlEntries_0_hasException=0;
    io_rdataCtrlEntries_0_committed=0;
    io_rdataCtrlEntries_0_isCbo=0;
    io_rdataCtrlEntries_0_unalignWithin16Byte=0;
    io_rdataCtrlEntries_1_dataValid=0;
    io_rdataCtrlEntries_1_addrValid=0;
    io_rdataCtrlEntries_1_vecInactive=0;
    io_rdataCtrlEntries_1_cross16Byte=0;
    io_rdataCtrlEntries_1_committed=0;
    io_rdataCtrlEntries_1_isCbo=0;
    io_rdataCtrlEntries_1_unalignWithin16Byte=0;
    io_deqCtrlEntries_0_dataValid=0;
    io_deqCtrlEntries_0_addrValid=0;
    io_deqCtrlEntries_0_waitStoreS2=0;
    io_deqCtrlEntries_0_vecInactive=0;
    io_deqCtrlEntries_0_cross16Byte=0;
    io_deqCtrlEntries_0_hasException=0;
    io_deqCtrlEntries_0_committed=0;
    io_deqCtrlEntries_0_handleFinish=0;
    io_deqCtrlEntries_0_isCbo=0;
    io_deqCtrlEntries_0_unalignWithin16Byte=0;
    io_deqCtrlEntries_1_dataValid=0;
    io_deqCtrlEntries_1_addrValid=0;
    io_deqCtrlEntries_1_waitStoreS2=0;
    io_deqCtrlEntries_1_vecInactive=0;
    io_deqCtrlEntries_1_cross16Byte=0;
    io_deqCtrlEntries_1_hasException=0;
    io_deqCtrlEntries_1_committed=0;
    io_deqCtrlEntries_1_handleFinish=0;
    io_deqCtrlEntries_1_isCbo=0;
    io_deqCtrlEntries_1_unalignWithin16Byte=0;
    io_deqDataEntries_0_vaddr=0;
    io_deqDataEntries_0_paddrHigh=0;
    io_deqDataEntries_0_cboType=0;
    io_toUncacheBuffer_req_ready=0;
    io_toUncacheBuffer_idResp_valid=0;
    io_toUncacheBuffer_idResp_bits_mid=0;
    io_toUncacheBuffer_idResp_bits_is2lq=0;
    io_toUncacheBuffer_idResp_bits_nc=0;
    io_toUncacheBuffer_resp_valid=0;
    io_toDCache_req_ready=0;
    io_toDCache_resp_valid=0;
    io_toDCache_resp_bits_denied=0;
    io_toDCache_resp_bits_corrupt=0;
    io_writeToSbuffer_req_0_ready=0;
    io_writeToSbuffer_req_1_ready=0;
    io_writeBack_ready=0;
    io_sbufferCtrl_resp_empty=0;
    io_rdataPtrExt_0_first_flag=0;
    io_rdataPtrExt_0_second_flag=0;
    io_rdataPtrExt_0_value=0;
    io_deqPtrExt_0_first_flag=0;
    io_deqPtrExt_0_second_flag=0;
    io_deqPtrExt_0_value=0;
    io_deqPtrExt_1_first_flag=0;
    io_deqPtrExt_1_second_flag=0;
    io_deqPtrExt_1_value=0;
    io_validCnt=0;
    io_fromVirtualStoreQueue_headRobIdx_flag=0;
    io_fromVirtualStoreQueue_headRobIdx_value=0;
    io_fromUnalignQueue_valid=0;
    io_fromUnalignQueue_bits_paddr=0;
    io_fromUnalignQueue_bits_sqIdx_first_flag=0;
    io_fromUnalignQueue_bits_sqIdx_second_flag=0;
    io_fromUnalignQueue_bits_sqIdx_value=0;
    reset=1;
    repeat(3) @(negedge clock);
    reset=0;
    repeat(2) @(negedge clock);
    cases=0;
    for (committed=0; committed<2; committed=committed+1)
      for (inactive=0; inactive<2; inactive=inactive+1)
        for (finished=0; finished<2; finished=finished+1) begin
          io_deqCtrlEntries_0_committed=1'(committed);
          io_deqCtrlEntries_0_vecInactive=1'(inactive);
          io_deqCtrlEntries_0_handleFinish=1'(finished);
          #1;
          // One committed entry can contribute at most one dequeue credit.  An
          // inactive entry that still carries handleFinish must not be counted
          // by both deqPtrVectorInactiveMove and uncacheMove.
          expected=int'(committed && (inactive || finished));
          actual=int'(io_sqDeqCnt);
          $display("CASE committed=%0d inactive=%0d handleFinish=%0d sqDeqCnt=%0d nextDeq=%0d expected=%0d",committed,inactive,finished,actual,io_deqPtrExtNext_0_value,expected);
          if (actual!=expected) $fatal(1,"unexpected actual RTL dequeue count");
          if (int'(io_deqPtrExtNext_0_value)!=expected) $fatal(1,"unexpected next dequeue pointer");
          cases=cases+1;
          @(negedge clock);
        end
    $display("RTL_CASES_PASS count=%0d expected=pre-fix/fixed contract",cases);
    $finish;
  end
endmodule
