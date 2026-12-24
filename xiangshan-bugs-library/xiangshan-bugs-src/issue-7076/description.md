### Before start

- [x] Checked the relevant RISC-V cache-block operation and XiangShan CHI interface documentation.
- [x] Searched existing issues and pull requests for this field mismatch.
- [x] Reproduced on the latest commit of the default branch.

### Branch

kunminghu-v3

### Describe the bug

On the memory-facing CHI DAT link from OpenLLC to OpenNCB, both beats of a `NonCopyBackWrData` packet carried `HomeNID = 2`. The sender and receiver saw identical 422-bit flits with FLITV asserted and reset deasserted.

The following values were sampled from a fresh full-chip simulation on the default branch at `d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d`.

| Rising edge | Opcode [52:49] | HomeNID [48:38] | TxnID | DataID |
| ---: | ---: | ---: | ---: | ---: |
| 8428 | 0x3 | 2 | 0 | 0 |
| 8429 | 0x3 | 2 | 0 | 2 |

The same field values were observed at edges 8428 and 8429 on the earlier XiangShan commit `120f25407b34454154b8ef8a5605784ceac908b0`.

### Expected behavior

Arm AMBA CHI Issue E.b (IHI 0050E.b), §2.5.5 (p. 2-89), requires HomeNID to be zero on data messages other than `CompData` and `DataSepResp`. Both `NonCopyBackWrData` beats should therefore carry zero. The observed discrepancy is in the packet encoding. Software-visible data corruption has not been established.

### Environment

Single-core `XSTop`, `DefaultConfig`, CHI Issue E.b, difftest enabled. The four-state simulation used Icarus Verilog 13.0 with `-DSYNTHESIS` and sv2v for Icarus compatibility. XSCache commit `a041f0750e8aa2a831298977e3fac3fbdde7c93b`.

### To reproduce

1. Generate the single-core configuration with `top.TopMain --config DefaultConfig --num-cores 1 --issue E.b --enable-difftest`. Connect the external AXI memory and boot at `0x80000000` in M-mode.
2. Run the following RV64 program. It dirties one 64-byte cache line at `0x80000400` and flushes it.

   ```asm
   .option norvc
   auipc t0, 0
   addi  t0, t0, 0x400
   li    t1, 0x35
   .irp off,0,8,16,24,32,40,48,56
     sd t1, \off(t0)
   .endr
   fence rw,rw
   .word 0x0022a00f    # cbo.flush (t0)
   fence rw,rw
   1: j 1b
   ```

3. On each rising edge with `XSTop.chi_openllc_opt.snLinkMonitor.io_out_tx_dat_flitv` asserted, sample the corresponding `io_out_tx_dat_flit`. For Opcode 3, check `flit[48:38] == 0`. The receiving word is `XSTop.chi_llcBridge_opt.io_chi_tx_dat_flit`. The observed transfer follows `WriteNoSnpFull` and the memory-side `CompDBIDResp`.

### Additional context

A possible source is the memory task's unconditional `homeNID := req_s4.tgtID`. MemUnit selects `NonCopyBackWrData` for TXDAT, and the packet builder copies the task's HomeNID. [MainPipe.scala](https://github.com/OpenXiangShan/XSCache/blob/a041f0750e8aa2a831298977e3fac3fbdde7c93b/src/main/scala/openLLC/MainPipe.scala#L440-L441) · [MemUnit.scala](https://github.com/OpenXiangShan/XSCache/blob/a041f0750e8aa2a831298977e3fac3fbdde7c93b/src/main/scala/openLLC/MemUnit.scala#L200-L209) · [Common.scala](https://github.com/OpenXiangShan/XSCache/blob/a041f0750e8aa2a831298977e3fac3fbdde7c93b/src/main/scala/openLLC/Common.scala#L129)

OpenAI Codex (GPT-6) assisted with the RTL investigation, trace decoding, and drafting this report.
