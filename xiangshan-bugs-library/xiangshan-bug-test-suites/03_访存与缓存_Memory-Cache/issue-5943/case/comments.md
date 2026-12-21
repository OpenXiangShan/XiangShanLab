# Comments for #5943

## weidingliu @ 2026-05-11T09:54:08Z

@youzi27  Please provide compilation and execution commands; I don't seem to be able to reproduce this issue.

## youzi27 @ 2026-05-11T10:57:10Z

@weidingliu Thanks for checking.

Here are the commands I used.

**Compilation**
```bash
Command being timed: "mill -i -Djvm-xmx=40G -Djvm-xss=256m xiangshan.test.runMain top.XiangShanSim --target-dir build/rtl --config MinimalConfig --issue E.b --firtool-opt --repl-seq-mem --repl-seq-mem-file=SimTop.sv.conf --num-cores 1 --target systemverilog --firtool-opt -O=release --disable-annotation-unknown --lowering-options=explicitBitcast,disallowLocalVariables,disallowPortDeclSharing,locationInfoStyle=none --split-verilog --dump-fir --enable-difftest --full-stacktrace"
```
**Run**
```bash

/***/dut/XiangShan-v2/build-v2/emu   -b 0 -e 0   -i /***/seeds_894_.elf   --diff /***/dut/XiangShan-v2/ready-to-run/riscv64-nemu-interpreter-so

## weidingliu @ 2026-05-12T06:41:18Z

@youzi27 That's interesting, i still can't reproduce this issue.  Maybe you should use `KunminghuV2Config` for testing.

BTW: We do not recommend using `MinimalConfig`, which is intended for rapid debugging during the development phase. `MinimalConfig` has some known issues relating to the number of queues.

## youzi27 @ 2026-05-13T03:46:44Z

@weidingliu  I rebuilt this configuration from scratch on a completely different machine, using commit f3cc750, and I **can still reproduce the issue.** I also tried to reproduce it with the default configuration, and confirmed that the issue does not appear there.
I understand that MinimalConfig is mainly intended for rapid debugging during development and may have known limitations related to the number of queues. If you think this issue is not important under this configuration, please feel free to close it.
Thanks again for your time!

## weidingliu @ 2026-05-13T06:23:23Z

@youzi27 Ah ha,  I finally reproduce this issue, I think this issue is a bug, which was introduced by (https://github.com/OpenXiangShan/XiangShan/commit/2bec9bddf90fa1ddd2690f344ef3f34e4346bb9e#diff-6db620258edc695befb5c4de9a76e239e89ff74d881e35a4ab978f931efb21aeR119) . 

The situiation is: 

* number of vector element is: 32; 
* all of the elements have exception;
* number of storeQueue is 20;

The `sqIdx` of element0 is (0, b), `vaddr` is 0x19; The `sqIdx` of element8  is (1, f), `vaddr` is 0x31.

`selectOldest` will occur a mistake.


I believe this issue will be occur in `DefaultConfig` @Anzooooo @linjuanZ

## ChrisYzcc @ 2026-12-02T07:18:15Z

I checked the latest commit on `kunminghu-v2`, and this issue appears to be fixed.

#6323, #6337
