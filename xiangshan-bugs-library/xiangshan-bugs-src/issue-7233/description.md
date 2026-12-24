## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything covering this root cause. *(Searched `AtomicsUnit`, `atom_override_xtval`, `tl_denied`, `tl_corrupt`, `canTriggerCacheError`; `#6343` / `#6980` concerned stale `hardwareError` bits across atomic operations, which is unrelated to the missing `atom_override_xtval` assignment on `tl_denied`/`tl_corrupt`.)*
- [x] I have reproduced the issue on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` and `kunminghu-v3@04d38fe2acf604921bc3fe74b34e39a93a0115bc` (and verified via git diff against both branch HEADs that `s_cache_resp_latch` in `AtomicsUnit.scala` is unchanged).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v3` *(also affects `kunminghu-v2`)*

## Describe the bug

When an atomic operation (`amoadd.d`, `lr.d`, etc.) fails early in `AtomicsUnit`'s `s_pm` state (e.g. misaligned address, trigger breakpoint, TLB page/access fault, or PMP/PBMT check failure), `AtomicsUnit` asserts `atom_override_xtval := true.B` so `io.exceptionInfo.valid` notifies `MemBlock` / `ExceptionInfoGen` to latch `rs1` (`vaddr`) for `mtval` / `stval`:

- `kunminghu-v2` (`src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:390-399`) and `kunminghu-v3` (`src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:404-413`) both handle DCache TileLink errors (`tl_denied` / `tl_corrupt`) later in `s_cache_resp_latch`, where they raise `exceptionVec(loadAccessFault)`, `exceptionVec(storeAccessFault)`, or `exceptionVec(hardwareError)`, **but omit `atom_override_xtval := true.B`**:

```scala
val canTriggerCacheError = dcache_resp_tl_error.asUInt.orR && io.csrCtrl.cache_error_enable // cacheErrorEnable in v3

exceptionVec(loadAccessFault)  := canTriggerCacheError && isLr && dcache_resp_tl_error.tl_denied
exceptionVec(storeAccessFault) := canTriggerCacheError && !isLr && dcache_resp_tl_error.tl_denied
exceptionVec(hardwareError)    := canTriggerCacheError && dcache_resp_tl_error.tl_corrupt && !dcache_resp_tl_error.tl_denied

resp_data := resp_data_wire
state := s_finish
out_valid := true.B
```

Downstream in `MemBlock` (`src/main/scala/xiangshan/mem/MemBlock.scala:1886-1935` and `build/rtl/MemBlock.sv:12813-12835,13135-13140` on `kunminghu-v2`; `src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala:162-211` on `kunminghu-v3`), `atomicsException` and `atomicsExceptionAddress` are only updated when `atomicsUnit.io.exceptionInfo.valid` (`= atom_override_xtval`) is asserted. Because `atom_override_xtval` remains `0`, `MemBlock` ignores `AtomicsUnit`'s `vaddr` (`rs1`) and reports a stale or unrelated `lsq.io.exceptionAddr.vaddr` into `mtval`/`stval`.

## Expected behavior

Whenever `canTriggerCacheError` raises `loadAccessFault`, `storeAccessFault`, or `hardwareError` in `s_cache_resp_latch`, `AtomicsUnit` must assert `atom_override_xtval := true.B` (matching `s_pm` behavior) so `io.exceptionInfo.valid` is high when `io.out.valid` / `io.out.toRob.valid` fires and `mtval`/`stval` receives `rs1`.

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS)
  - Verilator version: `Verilator 5.032`
- Repo
  - XiangShan `kunminghu-v2` commit id: `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (generated RTL `build/rtl/AtomicsUnit.sv`)
  - XiangShan `kunminghu-v3` commit id: `04d38fe2acf604921bc3fe74b34e39a93a0115bc` (generated RTL `build/rtl/AtomicsUnit.sv`)
- Build & Run
  - Verilator unit testbench directly driving emitted `build/rtl/AtomicsUnit.sv` (see commands below)

## To Reproduce

### 1. Assertion DPI shim (`xs_assert_shim.sv`)

```systemverilog
`ifndef XS_ASSERT_SHIM_SV
`define XS_ASSERT_SHIM_SV
import "DPI-C" function void xs_assert_v2(input string filename, input longint line);
`endif
```

### 2. Verilator harness for `kunminghu-v2` (`tb_v2.cpp`)

```cpp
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
```

### 3. Verilator harness for `kunminghu-v3` (`tb_v3.cpp`)

Same test sequence adapted to V3's port names (`io_in_bits_fuOpType`, `io_storeDataIn_0_bits_src_0`, `io_out_toRob_valid`, `io_out_toRob_bits_exceptionVec_{5,7,19}`, `io_csrCtrl_cacheErrorEnable`) and V3 op encodings (`AMOADD_D = 0x17`, `LR_D = 0x06`, where `amoOpcode = {fuOpType[6:4], fuOpType[0]}` and `amoSize = fuOpType[3:1]`).

```cpp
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
    dut->io_in_bits_fuOpType = 0;
    dut->io_in_bits_src_0 = 0;
    dut->io_in_bits_robIdx_flag = 0;
    dut->io_in_bits_robIdx_value = 0;
    dut->io_in_bits_robIdx_isFormer = 0;
    dut->io_in_bits_pdest = 0;
    dut->io_storeDataIn_0_valid = 0;
    dut->io_storeDataIn_0_bits_fuOpType = 0;
    dut->io_storeDataIn_0_bits_src_0 = 0;
    dut->io_storeDataIn_1_valid = 0;
    dut->io_storeDataIn_1_bits_fuOpType = 0;
    dut->io_storeDataIn_1_bits_src_0 = 0;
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
    dut->io_csrCtrl_cacheErrorEnable = 1;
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
    dut->io_in_bits_fuOpType = fuOpType;
    dut->io_in_bits_pdest = 1;
    dut->io_in_bits_src_0 = va;
    if (with_store_data) {
        dut->io_storeDataIn_0_valid = 1;
        dut->io_storeDataIn_0_bits_fuOpType = fuOpType;
        dut->io_storeDataIn_0_bits_src_0 = 0x12345678ULL;
    }

    int dcache_wait = 0;
    for (int cyc = 0; cyc < 40; ++cyc) {
        dut->eval();
        if (dut->io_exceptionInfo_valid) {
            r.excInfo_valid_any = true;
            r.excInfo_vaddr = dut->io_exceptionInfo_bits_vaddr;
        }
        if (dut->io_out_toRob_valid) {
            r.out_seen = true;
            r.cycles = cyc;
            r.exc5  = dut->io_out_toRob_bits_exceptionVec_5;
            r.exc7  = dut->io_out_toRob_bits_exceptionVec_7;
            r.exc19 = dut->io_out_toRob_bits_exceptionVec_19;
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
    const uint16_t AMOADD_D = 0x17;
    const uint16_t LR_D     = 0x06;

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

    print_res("V3_A_pmp_st",     rA);
    print_res("V3_B_tl_denied",  rB);
    print_res("V3_C_tl_corrupt", rC);
    print_res("V3_D_lr_denied",  rD);

    bool ok = rA.out_seen && rA.exc7 && rA.excInfo_valid_at_out && (rA.excInfo_vaddr == VA) &&
              rB.out_seen && rB.exc7 && !rB.excInfo_valid_any &&
              rC.out_seen && rC.exc19 && !rC.excInfo_valid_any &&
              rD.out_seen && rD.exc5 && !rD.excInfo_valid_any;

    std::printf("V3_BUG_CONFIRMED=%d\n", ok ? 1 : 0);
    delete dut;
    return ok ? 0 : 1;
}
```

### 4. Build and Run

```bash
# Against kunminghu-v2 build/rtl/AtomicsUnit.sv
verilator --cc --exe --build -j 4 --top-module AtomicsUnit --Mdir obj_v2 -o sim_v2 \
  -Wno-WIDTH -Wno-LITENDIAN -Wno-UNOPTFLAT -Wno-CMPCONST -Wno-UNSIGNED -Wno-DECLFILENAME \
  xs_assert_shim.sv <path-to-v2>/build/rtl/AtomicsUnit.sv tb_v2.cpp
./obj_v2/sim_v2

# Against kunminghu-v3 build/rtl/AtomicsUnit.sv
verilator --cc --exe --build -j 4 --top-module AtomicsUnit --Mdir obj_v3 -o sim_v3 \
  -Wno-WIDTH -Wno-LITENDIAN -Wno-UNOPTFLAT -Wno-CMPCONST -Wno-UNSIGNED -Wno-DECLFILENAME \
  xs_assert_shim.sv <path-to-v3>/build/rtl/AtomicsUnit.sv tb_v3.cpp
./obj_v3/sim_v3
```

### Observed Output

#### `kunminghu-v2` (`7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`)

```text
V2_A_pmp_st: out_seen=1 cyc=4 exc5(LAF)=0 exc7(SAF)=1 exc19(HWE)=0 excInfo_at_out=1 excInfo_any=1 vaddr=0xdeadbeef12345000
V2_B_tl_denied: out_seen=1 cyc=7 exc5(LAF)=0 exc7(SAF)=1 exc19(HWE)=0 excInfo_at_out=0 excInfo_any=0 vaddr=0xdeadbeef12345000
V2_C_tl_corrupt: out_seen=1 cyc=7 exc5(LAF)=0 exc7(SAF)=0 exc19(HWE)=1 excInfo_at_out=0 excInfo_any=0 vaddr=0xdeadbeef12345000
V2_D_lr_denied: out_seen=1 cyc=7 exc5(LAF)=1 exc7(SAF)=0 exc19(HWE)=0 excInfo_at_out=0 excInfo_any=0 vaddr=0xdeadbeef12345000
V2_BUG_CONFIRMED=1
```

#### `kunminghu-v3` (`04d38fe2acf604921bc3fe74b34e39a93a0115bc`)

```text
V3_A_pmp_st: out_seen=1 cyc=4 exc5(LAF)=0 exc7(SAF)=1 exc19(HWE)=0 excInfo_at_out=1 excInfo_any=1 vaddr=0xdeadbeef12345000
V3_B_tl_denied: out_seen=1 cyc=7 exc5(LAF)=0 exc7(SAF)=1 exc19(HWE)=0 excInfo_at_out=0 excInfo_any=0 vaddr=0xdeadbeef12345000
V3_C_tl_corrupt: out_seen=1 cyc=7 exc5(LAF)=0 exc7(SAF)=0 exc19(HWE)=1 excInfo_at_out=0 excInfo_any=0 vaddr=0xdeadbeef12345000
V3_D_lr_denied: out_seen=1 cyc=7 exc5(LAF)=1 exc7(SAF)=0 exc19(HWE)=0 excInfo_at_out=0 excInfo_any=0 vaddr=0xdeadbeef12345000
V3_BUG_CONFIRMED=1
```

Notice that in Case A (`pmp_st=1`), `io_exceptionInfo_valid` is asserted (`1`) and `vaddr = 0xdeadbeef12345000` is latched cleanly into `MemBlock` / `ExceptionInfoGen`. In Cases B, C, and D (`tl_denied` / `tl_corrupt`), `exceptionVec` raises the fault (`SAF`, `HWE`, `LAF`) while `io_exceptionInfo_valid` remains `0` on every cycle.

## Additional context

### Root Cause & Proposed Fix

In `AtomicsUnit.scala` (`s_cache_resp_latch`), assert `atom_override_xtval := true.B` whenever a cache error triggers an exception (also note `io.exceptionInfo.valid` should be asserted before or on `io.out.fire` in `s_finish` if latched sequentially by `MemBlock` / `ExceptionInfoGen`, matching `s_pm`):

```scala
val canTriggerCacheError = dcache_resp_tl_error.asUInt.orR && io.csrCtrl.cacheErrorEnable // cache_error_enable in v2

exceptionVec(loadAccessFault)  := canTriggerCacheError && isLr && dcache_resp_tl_error.tl_denied
exceptionVec(storeAccessFault) := canTriggerCacheError && !isLr && dcache_resp_tl_error.tl_denied
exceptionVec(hardwareError)    := canTriggerCacheError && dcache_resp_tl_error.tl_corrupt && !dcache_resp_tl_error.tl_denied
when (canTriggerCacheError && (dcache_resp_tl_error.tl_denied || dcache_resp_tl_error.tl_corrupt)) {
  atom_override_xtval := true.B
}
```

### AI Disclosure

AI-assisted tooling (an internal LLM coding/verification agent using Gemini) was used to help inspect the RTL source, construct the Verilator unit testbenches, and draft this report; all source line references and Verilator runs were directly verified by us.
