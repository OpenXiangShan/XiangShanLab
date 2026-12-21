# XiangShan Issue #6650 复现与根因分析

## 概要

Issue #6650 报告 `vmacc.vv`、`vmadd.vv`、`vnmsac.vv` 和 `vnmsub.vv` 的单宽整数乘加结果错误。在 2026-11-25 的 `kunminghu-v3` 基线上，原始附件的 15 个 ELF 中有 7 个复现了问题，错误结果与把目的寄存器原值（old-vd）按零参与运算一致。源码分析定位到后端将用于尾部保留的依赖消除规则应用到了 active 元素的算术源。[Issue #6650](https://github.com/OpenXiangShan/XiangShan/issues/6650)

## 基线与材料

| 项目 | 值 |
| --- | --- |
| 分支 | `kunminghu-v3` |
| 复现基线 | `d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d`，2026-11-25 |
| Issue 报告版本 | `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`，2026-09-28 |
| 原始附件 | [`xs_vmacc.zip`](https://github.com/user-attachments/files/32793284/xs_vmacc.zip)，SHA-256 `87532963529136a7e60de510657dc71f10a2f353a68c79c795a6347991d318bd` |
| 配置 | `DefaultConfig`，`NUM_CORES=1`，`ISSUE=E.b`，VLEN=128 |
| 构建参数 | `DISABLE_PERF=1`，`DISABLE_ALWAYSDB=1`，`EMU_THREADS=16`，`OPT_FAST=-O3` |
| 工具 | Mill 0.12.17、Verilator 5.052、OpenJDK 21.0.13.1、GCC 13.3 |
| 运行参数 | `emu -i <elf> --no-diff -C 200000` |

基线子模块如下。

| 子模块 | commit |
| --- | --- |
| `difftest` | `ecdf41e225a93699b9a1141ec4d0fc1ff485b890` |
| `ready-to-run` | `4cf9983569432035d41956c65e6a58724b5954be` |
| `yunsuan` | `267ff736e7acd8e0fe8d13710581e4902a8a8a6c` |
| `XSCache` | `a041f0750e8aa2a831298977e3fac3fbdde7c93b` |
| `rocket-chip` | `a2df1a42399cfe2b343eeb5293796268dc2bc211` |
| `utility` | `eb8e12b00a33e4716e7778175f6dd45b7a3a9ede` |

本文的复现和源码分析均基于上表的 V3 提交。ChrisYzcc 在 2026-10-01 说明 V3 向量支持仍在开发，并建议使用 V2 进行测试和研究。V2 在同一用例下的行为尚未验证。[Issue 评论](https://github.com/OpenXiangShan/XiangShan/issues/6650#issuecomment-5925092725)

## 复现方法

检出准确基线并初始化子模块。

```bash
export NOOP_HOME=/path/to/XiangShan
export CASE_DIR=/path/to/XiangShanLab/xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6650

git -C "$NOOP_HOME" fetch origin kunminghu-v3
git -C "$NOOP_HOME" switch --detach d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d
git -C "$NOOP_HOME" submodule update --init --recursive
```

构建基线。

```bash
PATH=/path/to/mill-0.12.17-bin:$PATH NOOP_HOME="$NOOP_HOME" \
  "$CASE_DIR/bug-replay/build.sh"
```

使用支持 `rv64gcv` 的 RISC-V GCC 运行仓库内用例。默认使用 PATH 上的 `riscv64-unknown-elf-gcc` 或 `riscv64-linux-gnu-gcc`。[Makefile](bug-replay/Makefile)

```bash
EMU="$NOOP_HOME/build/emu" "$CASE_DIR/bug-replay/run.sh" replay
```

扫描 NOP 间隔。

```bash
EMU="$NOOP_HOME/build/emu" "$CASE_DIR/bug-replay/run.sh" sweep
```

解压原始附件并回放 15 个 ELF。

```bash
unzip xs_vmacc.zip -d /path/to/xs_vmacc
EMU="$NOOP_HOME/build/emu" "$CASE_DIR/bug-replay/run.sh" original /path/to/xs_vmacc/xs_vmacc
```

基线上三组命令预期分别报告 `5/10 cases failed`、`7/23 cases failed` 和 `7/15 cases failed`，均以退出码 1 结束。脚本以 `RESULT:` 的内存回读值判定指令是否算对。原始附件中的用例即使算错也可能打印 `HIT GOOD TRAP`。[run.sh](bug-replay/run.sh)

## 复现结果

### 原始附件

15 个 ELF 中有 8 个通过、7 个失败。[原始用例日志](bug-replay/logs/baseline-current/original-summary.txt)

| 失败用例 | 基线回读 | 期望值 |
| --- | --- | --- |
| `t8_vmacc_vl1_gap` | `00` | `01` |
| `t29_vmacc_full_nops64_novset`、`t30_vmacc_full_gap64` | `02 04 ... 20` | `03 06 ... 30` |
| `t31_vmacc_vl1_vset_early` | `00` | `01` |
| `t32_vmadd_gap64` | `01 02 ... 10` | `03 06 ... 30` |
| `t33_vnmsac_gap64` | `fe fc ... e0` | `ff fe ... f0` |
| `t34_vnmsub_gap64` | `01 02 ... 10` | `ff fe ... f0` |

`t29` 的 NEMU 对拍在 PC `0x00800000a8` 报告向量寄存器 `v3` 的高低两半均不一致。寄存器中的差异与内存回读的错误序列一致。[t29-nemu.log](bug-replay/logs/baseline-current/t29-nemu.log)

### 仓库内回放与 NOP 扫描

10 个回放用例中有 5 个失败。四条乘加指令的 `gap64` 用例产生与原始附件相同的整向量错误序列，`vmacc-ta-vl1` 回读 `02`，期望值为 `03`。`vmacc-gap0`、`vmacc-tu-vl1`、`vmacc-tu-full`、`vmacc-late-vl` 和 `vmul-gap64` 通过。[基线结果摘要](bug-replay/latest-baseline-summary.txt)

对 `vmacc.vv` 的 `VL=16`、`e8,m1,ta,ma` 用例扫描了 23 个 NOP 间隔。0 至 43 条 NOP 范围内的 16 个采样点全部通过，44、45、46、47、48、56 和 64 条 NOP 的 7 个采样点全部失败，回读均为 `02 04 ... 20`。43 和 44 之间的变化只适用于此次构建的程序布局与仿真配置。[基线扫描日志](bug-replay/logs/baseline-current/sweep-summary.txt)

## 指令语义与触发条件

四条指令的 active 元素都读取 old-vd。

| 指令 | active 元素结果 |
| --- | --- |
| `vmacc.vv vd, vs1, vs2` | `vd_old + vs1 * vs2` |
| `vnmsac.vv vd, vs1, vs2` | `vd_old - vs1 * vs2` |
| `vmadd.vv vd, vs1, vs2` | `vs2 + vs1 * vd_old` |
| `vnmsub.vv vd, vs1, vs2` | `vs2 - vs1 * vd_old` |

`vta` 和 `vma` 分别控制尾部和被掩码关闭的目的元素。active 元素仍需读取 old-vd。仓库内回放程序为 16 个 lane 准备 `old_vd=1..16`、`vs1=2` 和 `vs2=1..16`。以 `vmacc.vv` 的第一个 lane 为例，预期结果是 `1 + 2 * 1 = 3`，失败用例回读为 `02`，与 old-vd 取零时的结果一致。[vmacc.S](bug-replay/vmacc.S)

在基线上，`ta,ma` 非掩码用例插入 64 条 NOP 后可以复现。保持指令、输入和向量配置相同，`vmacc-gap0` 通过，`vmacc-gap64` 失败。这与 Dispatch 依据 VL 就绪状态决定是否执行依赖消除的逻辑一致。实际用例中的 VL 就绪时刻需要内部波形确认。

## 根因

![根因概述。Decode 生成 readVdAsSrc，但输出没有单独传递该标记。Rename 交出旧 vd 的物理寄存器编号。VL 就绪且满足尾部依赖消除条件时，Dispatch 清除第三源，乘加按旧 vd 为零计算。](root-cause-overview.png)

以复现用例的向量配置 `e8,m1` 为例，`SplitTable` 将四条指令映射到相应的 `*_e8` 微操作。YunSuan 的这四个微操作定义都带有 `Src3Vp`，表示第三源是向量寄存器。生成译码表时，`OpcodeUtil.genUopInfoRenameBitPat` 用下面的判断把 `readVdAsSrc` 编为 `1`。[SplitTable.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala#L914-L921)、[YunSuan Opcodes.scala](https://github.com/OpenXiangShan/YunSuan/blob/267ff736e7acd8e0fe8d13710581e4902a8a8a6c/src/main/scala/yunsuan/encoding/Opcode/Opcodes.scala#L1764-L1779)、[Opcode.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/decode/opcode/Opcode.scala#L1082-L1089)

```scala
readVdAsSrc = this.getSrc3Type.contains(Operand.VP)
```

`fromVecChannelUop` 用逻辑或（`||`）将两个布尔条件合并为 `src3Ren`。在 `ta,ma` 的乘加用例中，`readVdAsSrc` 为 `1`，因为活跃元素的乘加需要读取旧 `vd`。`vdDepElim =/= VdDepElim.Always` 为 `0`，因为尾部和掩码策略允许省略用于保留旧值的依赖。两个条件做逻辑或得到 `src3Ren = 1`，因此旧 `vd` 仍会被登记为第三源。[VectorDecodeChannel.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannel/VectorDecodeChannel.scala#L230-L241)、[DecodeChannels.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala#L393-L408)

```scala
uop.src3Ren := vuop.renameInfo.readVdAsSrc || vuop.vdDepElim =/= VdDepElim.Always
```

通用 `DecodeChannelOutput` 没有独立的 `readVdAsSrc` 字段。`DecodeStage` 根据 `src3Ren` 把第三源类型和逻辑寄存器编号交给 Rename，Rename 再把旧 `vd` 对应的物理寄存器编号交给 Dispatch。Dispatch 因此知道第三源是向量寄存器，但这个类型没有记录它是算术输入还是为了保留尾部或被掩码关闭的元素。[DecodeChannels.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala#L322-L363)、[DecodeStage.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala#L168-L174)、[Rename.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/rename/Rename.scala#L563-L566)

Dispatch 在 VL 就绪时依据 `ignoreTail` 和 `ignoreWhole` 计算 `ignoreOldVdVec`。`ta,ma` 非掩码用例满足 `ignoreWhole` 条件，`ignoreTail` 则包含 `vl=VLMAX` 的判断。[Dispatch.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala)

```scala
ignoreOldVdVec(i) := vlBusyTable.io.read(i).resp && (ignoreTail || ignoreWhole) &&
  !FuType.isStore(fromRename(i).bits.fuType)

fromRenameUpdate(i).bits.srcType(numRegSrcVf - 1) := Mux(
  SrcType.isVp(fromRename(i).bits.srcType(numRegSrcVf - 1)) && ignoreOldVdVec(i),
  SrcType.no,
  fromRename(i).bits.srcType(numRegSrcVf - 1)
)
```

当 `ignoreOldVdVec` 生效时，Dispatch 跳过 old-vd 的 busy 检查，并将向量第三源的类型改为 `SrcType.no`。执行单元随后按零值源计算，得到与回放一致的错误结果。对照用例 `vmul` 的 active 元素只读取两个显式源，消除 old-vd 不影响乘法结果。

Issue Queue 中还有一处类似逻辑。VL 写回唤醒等待该值的指令时，`vlIsNonZero && (ignoreTail || ignoreWhole)` 参与判断是否将向量第三源改成 `SrcType.no`。这条路径来自静态源码分析。现有回放没有采集内部波形，也未单独确认该路径被触发。[EntryBundles.scala](https://github.com/OpenXiangShan/XiangShan/blob/d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d/src/main/scala/xiangshan/backend/issue/EntryBundles.scala)
