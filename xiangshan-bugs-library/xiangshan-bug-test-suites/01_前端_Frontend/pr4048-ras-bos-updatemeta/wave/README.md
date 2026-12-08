# 波形证据

本案例用 `wave` oracle 判定。VCD 单份约 200 MB，**不归档**；按下面的命令
现场生成后跑 `oracle/check_wave.py`。

## 生成命令

缺陷版：

```bash
/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-c092d579936147e86e9bd35883ab10f6d7488f08 \
  -i testcase/pr4048_repro.bin --no-diff -C 500000 \
  --dump-wave --wave-path /tmp/pr4048.bug.vcd -b 9200 -e 9800
```

修复版把 emu 换成
`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-a6696f0689c635c85d4f0c38a1d793abed06618f`，
输出 `/tmp/pr4048.fix.vcd`。

判定：

```bash
python3 oracle/check_wave.py --bug /tmp/pr4048.bug.vcd --fix /tmp/pr4048.fix.vcd
```

期望最后一行 `RESULT pr4048 BUG`。

## 窗口与 scope

- 窗口：`[9200, 9800]`，程序共 10,862 拍；
- scope：`TOP.SimTop.l_soc.core_with_l2.core.frontend.inner_bpu.predictors`
  （取 `io_update_bits_pc`）；
- scope：`...predictors.ras`（取更新限定信号）；
- scope：`...predictors.ras.RASStack`（取提交侧 meta）。

| 信号 | 宽度 | 含义 |
|---|---:|---|
| `ras.updateValid` | 1 | 已提交的 BPU 更新（`RegNext(io.update.valid)`） |
| `ras.update_r_ftb_entry_isCall` | 1 | 该更新块尾是 call |
| `ras.update_r_ftb_entry_isRet` | 1 | 该更新块尾是 ret |
| `ras.updateMeta_ssp` | 4 | 缺陷版为陈旧 meta；修复版为当前块 meta |
| `ras.updateMeta_TOSW_value` | 5 | 同上 |
| `ras.RASStack.io_commit_meta_ssp` | 4 | 写进提交栈的 ssp |
| `ras.RASStack.io_commit_meta_TOSW_value` | 5 | 写进提交栈的 TOSW |
| `predictors.io_update_bits_pc` | 50 | 该更新的取指块 PC |

## 逐拍取值（修复版；缺陷版在相同拍保持旧值）

| 拍 | 取指块 PC | isCall/isRet | 修复版 ssp/TOSW | 缺陷版 ssp/TOSW |
|---|---|---|---:|---:|
| 9378 | `0x8000003c`（`puts` 入口） | 0/0 | `0x1 / 0x6` | `0x0 / 0x5` |
| 9562 | `0x80000074` | 0/0 | `0x1 / 0x7` | `0x0 / 0x6` |

两版的 call/ret 更新锁存行为一致，差异只在非 call/ret 更新。

## 重复与对照

- `oracle/repeat_5x.log`：bug/fix 各 5 次，5/5 `RESULT pr4048 BUG`，
  且事件拍号完全相同；
- `oracle/control_results.log`：同版本两次、两端互换、零更新程序均为
  `RESULT pr4048 PASS`；
- 零更新对照程序：`wave/control_no_call.S`。
