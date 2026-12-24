#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include "VAtomicsUnit.h"
#include "verilated.h"

extern "C" void xs_assert_v2(const char* filename, long long line) {
    std::fprintf(stderr, "XS_ASSERT_V2 failed at %s:%lld\n", filename, line);
    std::abort();
}

static void step(VAtomicsUnit* dut) {
    dut->clock = 0;
    dut->eval();
    dut->clock = 1;
    dut->eval();
}

struct Result {
    int cycles;
    bool out_seen;
    bool exc5, exc7, exc19;
    bool excInfo_valid_any;
    bool excInfo_valid_at_out;
    uint64_t excInfo_vaddr;
};

static void clear_inputs(VAtomicsUnit* dut) {
    dut->io_hartId = 0;
    dut->io_in_valid = 0;
    dut->io_in_bits_uop_fuOpType = 0;
    dut->io_in_bits_uop_rfWen = 0;
    dut->io_in_bits_uop_pdest = 0;
    dut->io_in_bits_uop_robIdx_flag = 0;
    dut->io_in_bits_uop_robIdx_value = 0;
    dut->io_in_bits_src_0 = 0;
    dut->io_storeDataIn_0_valid = 0;
    dut->io_storeDataIn_0_bits_uop_fuOpType = 0;
    dut->io_storeDataIn_0_bits_data = 0;
    dut->io_storeDataIn_1_valid = 0;
    dut->io_storeDataIn_1_bits_uop_fuOpType = 0;
    dut->io_storeDataIn_1_bits_data = 0;
    dut->io_out_ready = 1;
    dut->io_dcache_req_ready = 1;
    dut->io_dcache_resp_valid = 0;
    for (int i = 0; i < 4; ++i) dut->io_dcache_resp_bits_data[i] = 0;
    dut->io_dcache_resp_bits_miss = 0;
    dut->io_dcache_resp_bits_replay = 0;
    dut->io_dcache_resp_bits_tl_error_tl_denied = 0;
    dut->io_dcache_resp_bits_tl_error_tl_corrupt = 0;
    dut->io_dcache_resp_bits_id = 0;
    dut->io_dcache_block_lr = 0;
    dut->io_dtlb_resp_valid = 0;
    dut->io_dtlb_resp_bits_paddr_0 = 0;
    dut->io_dtlb_resp_bits_gpaddr_0 = 0;
    dut->io_dtlb_resp_bits_fullva = 0;
    dut->io_dtlb_resp_bits_pbmt_0 = 0;
    dut->io_dtlb_resp_bits_miss = 0;
    dut->io_dtlb_resp_bits_isForVSnonLeafPTE = 0;
    dut->io_dtlb_resp_bits_excp_0_gpf_ld = 0;
    dut->io_dtlb_resp_bits_excp_0_gpf_st = 0;
    dut->io_dtlb_resp_bits_excp_0_pf_ld = 0;
    dut->io_dtlb_resp_bits_excp_0_pf_st = 0;
    dut->io_dtlb_resp_bits_excp_0_af_ld = 0;
    dut->io_dtlb_resp_bits_excp_0_af_st = 0;
    dut->io_pmpResp_ld = 0;
    dut->io_pmpResp_st = 0;
    dut->io_pmpResp_mmio = 0;
    dut->io_flush_sbuffer_empty = 1;
    dut->io_redirect_valid = 0;
    dut->io_csrCtrl_cache_error_enable = 1;
}

static void reset_dut(VAtomicsUnit* dut) {
    clear_inputs(dut);
    dut->reset = 1;
    for (int i = 0; i < 4; ++i) step(dut);
    dut->reset = 0;
    for (int i = 0; i < 2; ++i) step(dut);
}

static Result run_case(
    VAtomicsUnit* dut,
    uint16_t fuOpType,
    uint64_t va,
    uint64_t pa,
    bool pmp_st,
    bool tl_denied,
    bool tl_corrupt,
    bool with_store_data
) {
    reset_dut(dut);
    Result r{};

    dut->io_in_valid = 1;
    dut->io_in_bits_uop_fuOpType = fuOpType;
    dut->io_in_bits_uop_rfWen = 1;
    dut->io_in_bits_uop_pdest = 1;
    dut->io_in_bits_src_0 = va;
    if (with_store_data) {
        dut->io_storeDataIn_0_valid = 1;
        dut->io_storeDataIn_0_bits_uop_fuOpType = fuOpType;
        dut->io_storeDataIn_0_bits_data = 0x12345678ULL;
    }

    int dcache_wait = 0;
    for (int cyc = 0; cyc < 40; ++cyc) {
        dut->eval();
        if (dut->io_exceptionInfo_valid) {
            r.excInfo_valid_any = true;
            r.excInfo_vaddr = dut->io_exceptionInfo_bits_vaddr;
        }
        if (dut->io_out_valid) {
            r.out_seen = true;
            r.cycles = cyc;
            r.exc5  = dut->io_out_bits_uop_exceptionVec_5;
            r.exc7  = dut->io_out_bits_uop_exceptionVec_7;
            r.exc19 = dut->io_out_bits_uop_exceptionVec_19;
            r.excInfo_valid_at_out = dut->io_exceptionInfo_valid;
            r.excInfo_vaddr = dut->io_exceptionInfo_bits_vaddr;
            break;
        }

        dut->io_dtlb_resp_valid = dut->io_dtlb_req_valid ? 1 : 0;
        dut->io_dtlb_resp_bits_paddr_0 = pa;
        dut->io_dtlb_resp_bits_fullva = va;
        dut->io_dtlb_resp_bits_pbmt_0 = 0;
        dut->io_dtlb_resp_bits_miss = 0;
        dut->io_pmpResp_st = pmp_st ? 1 : 0;

        if (dut->io_dcache_req_valid) {
            dcache_wait = 1;
        }
        if (dcache_wait == 2) {
            dut->io_dcache_resp_valid = 1;
            dut->io_dcache_resp_bits_tl_error_tl_denied = tl_denied ? 1 : 0;
            dut->io_dcache_resp_bits_tl_error_tl_corrupt = tl_corrupt ? 1 : 0;
            dcache_wait = 3;
        } else {
            dut->io_dcache_resp_valid = 0;
            dut->io_dcache_resp_bits_tl_error_tl_denied = 0;
            dut->io_dcache_resp_bits_tl_error_tl_corrupt = 0;
            if (dcache_wait == 1) dcache_wait = 2;
        }

        step(dut);
        dut->io_in_valid = 0;
        dut->io_storeDataIn_0_valid = 0;
    }
    return r;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    auto* dut = new VAtomicsUnit;

    const uint64_t VA = 0xdeadbeef12345000ULL;
    const uint64_t PA = 0x0000008012345000ULL;
    const uint16_t AMOADD_D = 0x0f; // LSUOpType.amoadd_d = b001111
    const uint16_t LR_D     = 0x03; // LSUOpType.lr_d     = b000011

    Result rA = run_case(dut, AMOADD_D, VA, PA, true,  false, false, true);
    Result rB = run_case(dut, AMOADD_D, VA, PA, false, true,  false, true);
    Result rC = run_case(dut, AMOADD_D, VA, PA, false, false, true,  true);
    Result rD = run_case(dut, LR_D,     VA, PA, false, true,  false, false);

    auto print_res = [](const char* name, const Result& r) {
        std::printf(
            "%s: out_seen=%d cyc=%d exc5(LAF)=%d exc7(SAF)=%d exc19(HWE)=%d excInfo_at_out=%d excInfo_any=%d vaddr=0x%llx\n",
            name, (int)r.out_seen, r.cycles, (int)r.exc5, (int)r.exc7, (int)r.exc19,
            (int)r.excInfo_valid_at_out, (int)r.excInfo_valid_any, (unsigned long long)r.excInfo_vaddr
        );
    };

    print_res("V2_A_pmp_st",     rA);
    print_res("V2_B_tl_denied",  rB);
    print_res("V2_C_tl_corrupt", rC);
    print_res("V2_D_lr_denied",  rD);

    bool ok = rA.out_seen && rA.exc7 && rA.excInfo_valid_at_out && (rA.excInfo_vaddr == VA) &&
              rB.out_seen && rB.exc7 && !rB.excInfo_valid_any &&
              rC.out_seen && rC.exc19 && !rC.excInfo_valid_any &&
              rD.out_seen && rD.exc5 && !rD.excInfo_valid_any;

    std::printf("V2_BUG_CONFIRMED=%d\n", ok ? 1 : 0);
    delete dut;
    return ok ? 0 : 1;
}
