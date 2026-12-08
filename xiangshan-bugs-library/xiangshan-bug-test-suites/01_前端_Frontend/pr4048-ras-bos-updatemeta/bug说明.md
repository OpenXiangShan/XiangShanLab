# #4048 RAS：提交时 BOS 指针使用了陈旧的 updateMeta

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`a6696f0689c635c85d4f0c38a1d793abed06618f`
  （2024-12-18 12:25:54 +0800，zhou tao，
  “fix(RAS): bos pointer needs to be updated when the instruction is
  committed (#4048)”），1 个文件、+5/−4：
  `src/main/scala/xiangshan/frontend/newRAS.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/4048
- 清单条目（`build/desc_101_200.tsv` 序号 184）：
  “reset with RAS update registers not reset (A) ∧ committed inst is neither
  call nor ret (update.valid=1 ∧ ¬is_call ∧ ¬is_ret) (B) ∧ updateMeta stale
  (C) ⇒ BOS pointer updated from old updateMeta ⇒ RAS pointer corrupted ⇒
  RAS tolerance broken; temporal relation not specified”
- Bug 版本 emu：`emu-c092d579936147e86e9bd35883ab10f6d7488f08`
  （修复提交的直接父提交）
- 修复版 emu：`emu-a6696f0689c635c85d4f0c38a1d793abed06618f`
- 测试程序：`pr4048_repro.S`（`.elf/.bin/.disasm.txt` 同目录，433 B）
- 运行日志：`pr4048_repro.baseline.log`、`pr4048_repro.fixed.log`
- 判定：`oracle/check_wave.py`（`wave` oracle）
- 类别：`frontend` / RAS / 提交时 BOS 元数据

## 缺陷（来自 diff）

```scala
// newRAS.scala（改前）
// To improve Clock Gating Efficiency
update.meta := RegEnable(io.update.bits.meta,
                         io.update.valid && (io.update.bits.is_call || io.update.bits.is_ret))
val updateMeta = update.meta.asTypeOf(new RASMeta)

// newRAS.scala（改后）
val updateMeta = RegEnable(io.update.bits.meta.asTypeOf(new RASMeta), io.update.valid)
```

改前 `update.meta` 只在 **call/ret** 提交时锁存，`updateMeta` 直接取这个
保持寄存器；而提交侧栈元数据的更新是每次 `update.valid` 都发生的：

```scala
val updateValid = RegNext(io.update.valid, init = false.B)
stack.commit_valid      := updateValid
stack.commit_push_valid := updateValid && update.is_call_taken
stack.commit_pop_valid  := updateValid && update.is_ret_taken
stack.commit_meta_TOSW  := updateMeta.TOSW
stack.commit_meta_ssp   := updateMeta.ssp
```

因此，当提交的取指块既不是 call 也不是 ret 时，缺陷版把上一条 call/ret
的旧 meta 写进已提交栈：

- `RASStack` 的 BOS 追赶逻辑按陈旧指针执行：

  ```scala
  when(io.commit_push_valid) { BOS := io.commit_meta_TOSW }
  .elsewhen(io.commit_valid && (distanceBetween(io.commit_meta_TOSW, BOS) > 2.U)) {
    BOS := specPtrDec(io.commit_meta_TOSW)
  }
  ```

- reset 后第一次更新时，缺陷版 `commit_meta_*` 甚至是未锁存的复位值，
  与当前块 meta 不一致。

修复版每次 `io.update.valid` 都锁存当前 meta。提交说明同时指出：为及时
更新 RAS 容错状态，放弃了这 9 个寄存器的时钟门控收益。

## 触发条件

| 条件 | 说明 |
|---|---|
| C1：`io.update.valid = 1` | 一个 FTB 取指块提交 |
| C2：`isCall = 0 ∧ isRet = 0` | 该取指块块尾不是 call/ret |
| C3：当前块 meta ≠ 保持的旧 meta | 普通 call 即可满足 |

| 输入（指令序列） | 缺陷版 | 修复版 |
|---|---|---|
| `call f` 提交（meta = pre-call） | 锁存 pre-call meta | 锁存 pre-call meta |
| 被调函数第一个非 call/ret 块提交（meta = post-call） | `commit_meta_*` 保持 pre-call | `commit_meta_*` 前进到 post-call |
| 后续 BOS 追赶 | 按 pre-call 陈旧指针计算 | 按 post-call 当前指针计算 |

本程序里的具体触发点是 `call puts`：`puts` 入口块（`0x8000003c`）提交时，
正确 meta 是 post-call（TOSW 6），缺陷版仍是 pre-call（TOSW 5）。

## 测试程序

`pr4048_repro.S`：M 模式裸机程序，设置 `sp = 0x80100000` 和默认 trap
向量后，依次执行

```text
call wave_begin  ->  call f  ->  call wave_end  ->  call puts("DONE pr4048")  ->  halt
f:  li t0,0; beqz t0,1f; nop; 1: ret
```

程序只需要经过一次 `call` 并提交其后的一个非 call/ret 取指块。结果通过
UART 输出 `DONE pr4048`，`halt` 指令进入 HIT GOOD TRAP。

程序**不打印** `BUG`/`PASS`；两版架构结果相同，判定完全由波形 oracle 完成。

## 实测关键日志

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `c092d579` | `DONE pr4048`、`HIT GOOD TRAP at pc = 0x8000017e`、`instrCnt = 433, cycleCnt = 10,862` | 正常结束 |
| fix emu `a6696f06` | 同上，逐字相同 | 正常结束 |

两版 `instrCnt`、`cycleCnt`、结束 PC 完全一致，验证了“架构不可见”。

## difftest

**不适用**：缺陷不影响架构状态，difftest 在 log/commit 级必然一致。
本案例两份日志均用 `--no-diff` 生成。

## 波形证据

- 窗口：`[9200, 9800]`；程序共 10,862 拍；
- 实例：`TOP.SimTop.l_soc.core_with_l2.core.frontend.inner_bpu.predictors.ras.RASStack`；
- 生成命令与完整信号表见 [`wave/README.md`](wave/README.md)；
- VCD 单份约 200 MB，不归档。

判据：遍历 `ras.updateValid` 的每个上升沿，若同拍
`update_r_ftb_entry_isCall = isRet = 0` 且 `RASStack.io_commit_meta_ssp/
io_commit_meta_TOSW_value` 相对上一拍发生变化，记为一次 advance。

| 拍 | 取指块 PC | 修复版 ssp/TOSW | 缺陷版 ssp/TOSW |
|---|---|---|---:|---:|
| 9378 | `0x8000003c`（`puts` 入口） | `0x1 / 0x6` | `0x0 / 0x5`（不动） |
| 9562 | `0x80000074` | `0x1 / 0x7` | `0x0 / 0x6`（不动） |

统计（`oracle/repeat_5x.log`，5 对运行全部相同）：

```text
bug: updates=19 non_callret_advances=0 callret_advances=6
fix: updates=19 non_callret_advances=2 callret_advances=5
RESULT pr4048 BUG
```

两版对 call/ret 提交都按 diff 语义锁存；修复版因为前一次非 call/ret
更新已经把 meta 前进到当前值，后续 call/ret advance 计数为 5，缺陷版为 6。
差异只出现在非 call/ret 更新上。

## 结论

**`reproduced`**（`wave` oracle）。

- 缺陷版：非 call/ret 取指块提交时 `commit_meta_TOSW/ssp` 不前进，保持
  上一条 call/ret 的旧 meta；
- 修复版：同一拍更新为当前块的 post-call meta；
- 两版 call/ret 提交的锁存行为一致，差异只出现在 diff 修改的路径上；
- 5 次重复、同版本重复、两端互换、零更新程序四类对照均符合预期。

## 备注（诚实说明）

- **本缺陷无法构造“有更新但不触发”的同形程序**：触发条件就是任意一次
  非 call/ret 的 RAS 更新，只要有更新就必然出现差异。因此对照采用“零更新
  程序 + 同版本重复 + 两端互换”，并在 `wave/README.md` 中写明。
- **reset 面另有证据**：一个无 call/ret 但含 `j` 的程序在第 8482 拍
  （PC `0x80000020`）第一次 RAS 更新时，修复版 `commit_meta_ssp/TOSW` 为
  `0xf/0x0`，缺陷版保持 `0x0/0x0`，对应提交说明中“reset 后 update 寄存器
  未复位、首次使用旧值”的场景。
- **架构级程序（旧版 `not_observable` 结论）**：此前用递归 `fib` 程序在
  两版上得到逐字相同的架构结果，只能说明该缺陷不改变架构状态；本案例
  改用内部信号 oracle 后才真正复现。
