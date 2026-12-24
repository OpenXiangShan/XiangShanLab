### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug


When two mcontrol6 address triggers match different active elements within the same 16-byte unit-stride vector load or store flow, XiangShan selects the trigger with the lower slot number instead of the one matching the earlier element.

In our test, we set vl = 4, e32, m1 with base address test_buf (0x80000240), and configure two M-mode equal-match load triggers:
- Trigger 0 (slot 0) on element 2 (test_buf + 8)
- Trigger 1 (slot 1) on element 0 (test_buf + 0)

When running vle32.v v1, (s4), XiangShan picks Trigger 0 and traps with vstart = 2 and mtval = test_buf + 8 instead of vstart = 0 and mtval = test_buf + 0 (and similarly on vse32.v). Worse, on vle32ff.v, because VMergeBuffer sees vstart = 2 != 0, it silently suppresses the mandatory element-0 breakpoint trap and truncates vl to 2.

With NEMU difftest enabled, emu immediately aborts on vle32.v:

```text
  mtval different at pc = 0x00800000c8, right = 0x0000000080000240, wrong = 0x0000000080000248
 v1_low different at pc = 0x00800000c8, right = 0x3b35059130551b20, wrong = 0x06ab6f3065c379bd
 vstart different at pc = 0x00800000c8, right = 0x0000000000000000, wrong = 0x0000000000000002
Core 0: ABORT at pc = 0x800000c8
```

Running standalone without difftest (emu --no-diff -C 12000), the test's own check on vstart == 0 and mtval == test_buf fails and jumps to fail at pc = 0x80000214.

### Expected behavior

Synchronous traps on vector memory instructions must report the lowest-numbered active element that traps. With Trigger 0 on element 2 and Trigger 1 on element 0, vle32.v, vse32.v, and vle32ff.v should all trap on element 0 with mcause = 3, vstart = 0, and mtval = test_buf + 0 (and vle32ff.v must not truncate vl).

### Environment


- Hardware
  - Memory (GB): 125
- Software
  - Operating system: Ubuntu 24.04.5 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - riscv64-unknown-elf-gcc version: 13.2.0
  - java version: openjdk version "11.0.33.1"
  - mill version: 0.12.3
  - verilator version: Verilator 5.050
- Repo
  - XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`
  - NEMU commit id (if difftest failed with NEMU): `ready-to-run` commit `05f8ea6` (`riscv64-nemu-interpreter-so`)
- Build & Run
  - Build command: `KunminghuV2MinimalConfig`, `make -C ./difftest emu NUM_CORES=1 RTL_SUFFIX=sv EMU_THREADS=2 WITH_CHISELDB=0 WITH_CONSTANTIN=0`
  - Run command (if applicable): `./build/emu -i test.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 200000 --stuck-check=20000` (also reproduces with `./build/emu --no-diff -i test.bin -C 12000`)

### To Reproduce


Attach [test.zip](https://github.com/user-attachments/files/36795588/test.zip) (contains test.S, link.ld, and test.bin).

Build and run:

```bash
riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -mcmodel=medany -nostdlib -nostartfiles -T link.ld test.S -o test.elf
riscv64-unknown-elf-objcopy -O binary test.elf test.bin
./build/emu -i test.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so -C 200000 --stuck-check=20000
./build/emu --no-diff -i test.bin -C 12000
```

What test.S does: programs Trigger 0 at test_buf + 8 (elem 2) and Trigger 1 at test_buf + 0 (elem 0), then runs vle32.v, vle32ff.v, and vse32.v with vl = 4, e32, checking that each traps with mcause = 3, vstart = 0, mtval = test_buf + 0 (and vl stays 4 on vle32ff.v).


### Additional context


Suspected cause:

In src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala (lines 267-273), BaseTrigger selects the winning trigger via PriorityEncoderOH over trigger slot index rather than over the lowest matching byte offset:

```scala
val triggerFireOH = PriorityEncoderOH(triggerFireVec)
val triggerVaddr  = Mux(triggerFireVec.asUInt.orR, PriorityMux(triggerFireOH, VecInit(tdataVec.map(_.tdata2))).asUInt, 0.U(VAddrBits.W))
val triggerMask   = Mux(triggerFireVec.asUInt.orR, PriorityMux(triggerFireOH, VecInit(tdataVec.map(x => UIntToOH(x.tdata2(lowBitWidth-1, 0))))).asUInt, 0.U((VLEN/8).W))
```

LoadUnit/StoreUnit derive vstart from triggerVaddr - vecBaseVaddr, so slot 0 (element 2) overrides slot 1 (element 0). In VMergeBuffer.scala (lines 288-307), the fault-only-first check sees vstart != 0 and suppresses the element-0 trap while trimming vl to 2. (The same global slot-priority issue also applies to DebugMode vs BreakpointExp selection across different elements.)

By inspection, kunminghu-v3 (47a3596ed3, Debug.scala lines 292-294) has the exact same code.

Possible fix:

When isVectorStride is true, pick the firing trigger with the lowest matching byte offset within the 16-byte flow (for example, OR-reduce the firing triggers' per-byte match masks and select the lowest set byte offset), using action/slot priority only to break ties on the same byte offset.
