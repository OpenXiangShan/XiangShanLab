### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

A legal `vmerge.vvm` instruction can retain the old destination register value instead of selecting `vs2` or `vs1` according to the mask.

Configuration:

```text
VLEN = 128
SEW  = 8
LMUL = 1
vl   = 16
vstart = 0
vtype  = 0     (vma=0, vta=0, vsew=8, vlmul=1)
```

The primary reproducer uses an all-zero mask:

```asm
vsetvli  t0, zero, e8, m1, tu, mu
vmv.v.i  v3, 0x0e     # old vd
vmv.v.i  v1, 0x03     # vs2
vmv.v.i  v2, 0x0f     # vs1
vmv.v.i  v0, 0        # all-zero mask
vmerge.vvm v3, v1, v2, v0
```

With an all-zero mask, every body element should select `vs2 = 0x03`. Instead:

```text
all-zero mask, old vd=0x0e:
    expected 0x03...03 (all 16 bytes)
    DUT      0x0e...0e
```

Changing only the initial destination confirms that the result follows old `vd`:

```text
all-zero mask, old vd=0x07:
    expected 0x03...03 (all 16 bytes)
    DUT      0x07...07
```

The sparse-mask case behaves the same way:

```asm
vmv.v.i v0, 0x01       # each v0 byte becomes 0x01; mask bits 0 and 8 set
vmerge.vvm v3, v1, v2, v0
```

`vmv.v.i` fills all 16 v0 bytes with `0x01`, so the raw register value is `0x0101...0101`; the low 16 mask bits are `0x0101`, meaning elements 0 and 8 have mask=1.

```text
sparse mask:
    expected 0x0303030f...
    DUT      0x0e...0e
```

With DiffTest disabled, `vmerge_zero` still terminates at the result-failure exit `0x800000c4` rather than the success exit `0x800000a0`, so the wrong `v3` value is not produced by the DiffTest comparison mechanism. The `move_ctrl` control case (`vmv.v.v v3, v1`) reaches its success exit; that control run had DiffTest disabled and confirms only that this tested move case works.

Although the no-diff logs print `HIT GOOD TRAP`, the workload uses distinct trap addresses to distinguish success from failure: `0x800000a0` is the success exit and `0x800000c4` is the result-failure exit. The observed `0x800000c4` is the result-mismatch path.

The `vmerge_zero` and `move_ctrl` binaries are identical except for the instruction at `0x80000048`:

```text
vmerge_zero: 0x5c1101d7  (vmerge.vvm v3, v1, v2, v0)
move_ctrl:   0x5e0081d7  (vmv.v.v v3, v1)
```

All setup and self-check instructions are identical. With an all-zero mask, the two instructions should produce the same result; only the vmerge binary reaches the failure path.

The difftest mismatch reported for the sparse test is:

```text
v3_low  different ... right = 0x030303030303030f, wrong = 0x0e0e0e0e0e0e0e0e
v3_high different ... right = 0x030303030303030f, wrong = 0x0e0e0e0e0e0e0e0e
```

The FAILED PC printed in some diff logs is outside the program text and should not be treated as the `vmerge` instruction PC; its cause was not analyzed here. The commit trace records the `vmerge` instruction at `pc = 0x80000048`, instruction word `0x5c1101d7` (the attached logs are from the current build).

### Expected behavior

For:

```asm
vmerge.vvm vd, vs2, vs1, v0
```

RISC-V Vector 1.0 defines:

```text
vd[i] = v0.mask[i] ? vs1[i] : vs2[i]
```

Therefore:

- for element `i`, mask bit `i` = 0 selects `vs2` (`v1 = 0x03`);
- for element `i`, mask bit `i` = 1 selects `vs1` (`v2 = 0x0f`);
- old `vd` is not a source operand;
- with all mask bits 0, every body element must be `vs2 = 0x03`;
- with v0 bytes all `0x01` (mask bits 0 and 8 set), the 16 bytes must be:

```text
0f 03 03 03 03 03 03 03 0f 03 03 03 03 03 03 03
```

and the four 32-bit words must be:

```text
0x0303030f, 0x03030303, 0x0303030f, 0x03030303
```

`vmerge` uses `vm=0`, but its mask selects between two data sources; it is not a normal write-enable. `vma` does not make the old `vd` a legal selected source.


### Environment

- Branch: `kunminghu-v3`
- Commit: `869d375d119a645b0dbb314fb1c9d2403f14053a`
- Configuration: MinimalConfig, NUM_CORES=1
- Build command: `make simv CONFIG=MinimalConfig NUM_CORES=1`
- Simulator: XiangShan `simv`, built from the current source with updated submodules
- Reference model: NEMU
- Compiler: riscv64-linux-gnu-gcc 12.1.1, `-march=rv64gcv -mabi=lp64d`
- Test programs use explicit `vsetvli ... tu, mu` policy
- Spike: unavailable in this environment due to a GLIBC_2.29 issue

Build provenance:

- `build_provenance.md` records the main source archive hash, submodule commits, build log, and `simv` SHA-256.
- The VCS compile was incremental; `build.log` records the recompilation step. The RTL-generation step used the `869d375` source.
- The copied build checkout retained old `.git` metadata, so the simulator banner may print `d42c05513b, dirty: 1`. The RTL was generated from the `869d375` source; the relevant files are unchanged between the two commits. The build log and source/submodule hashes are attached.

### To Reproduce

The attached binaries can be run directly; the attached sources can be rebuilt with the attached `link.ld`:

```bash
riscv64-linux-gnu-gcc -march=rv64gcv -mabi=lp64d -nostdlib \
  -Wl,--build-id=none -T link.ld -o vmerge_zero.elf vmerge_zero.S
riscv64-linux-gnu-objcopy -O binary vmerge_zero.elf vmerge_zero.bin

./simv +workload=$PWD/vmerge_zero.bin \
  +diff=$NOOP_HOME/ready-to-run/riscv64-nemu-interpreter-so \
  +dump-commit-trace
```

Experiments:

| Program | Mask | Initial vd | Expected | Observed DUT |
|---|---|---|---|---|
| `vmerge_zero` | all 0 | `0x0e` | all `0x03` | all `0x0e` |
| `vmerge_old7` | all 0 | `0x07` | all `0x03` | all `0x07` |
| `vmerge_sparse` | bits 0 and 8 | `0x0e` | `0x0303030f...` | all `0x0e` |
| `vmerge_ones` | all 1 | `0x0e` | all `0x0f` | all `0x0e` |
| `vmerge_zero` (DiffTest disabled) | all 0 | `0x0e` | success exit `0x800000a0` | result-failure exit `0x800000c4` |
| `move_ctrl` | — | — | all `0x03` | pass (DiffTest disabled) |

Attachments:

- `attachments/vmerge_zero.S`, `vmerge_zero.bin`, `vmerge_zero_sim.log`, `vmerge_zero_nodiff_sim.log`
- `attachments/vmerge_old7.S`, `vmerge_old7.bin`, `vmerge_old7_sim.log`, `vmerge_old7_nodiff_sim.log`
- `attachments/vmerge_sparse.S`, `vmerge_sparse.bin`, `vmerge_sparse_sim.log`
- `attachments/vmerge_ones.S`, `vmerge_ones.bin`, `vmerge_ones_sim.log`
- `attachments/move_ctrl.S`, `move_ctrl.bin`, `move_ctrl_sim.log`, `move_ctrl_nodiff_sim.log`
- `attachments/vmerge_repro.S`, `vmerge_repro_sim.log`
- `attachments/link.ld`
- `attachments/build_provenance.md`, `build.log`
- `SHA256SUMS`

[attachments.zip](https://github.com/user-attachments/files/36868249/attachments.zip)

### Additional context

The following is a **suspected root cause based on RTL inspection**; it has not yet been confirmed with internal signal waveforms.

There are two contributing factors in the current design.

**Factor 1 — known mask-input limitation.** `IssuePipe.scala:200-203` contains:

```text
src/main/scala/xiangshan/backend/vector/IssuePipe.scala:200-203
    //to do
    is2Next.bits.data.v0.foreach(_ := 0.U)
```

This zeroes the effective `v0` mask input in the current vector issue path. It is a known limitation already visible as a public TODO and explains why masked instructions currently see a zero mask.

**Factor 2 — suspected outer merge re-application.** After `VMove` has already used the mask to select between `vs2` and `vs1`, the outer `MergeUnit` applies the mask again:

```text
yunsuan/src/main/scala/yunsuan/vector/VectorMove/VMove.scala:53-58
    vmergeTmp(i) := Mux(mask(i), vs1, vs2)
    vmergeResult := Mux(vm, vs1, vmergeTmp)

src/main/scala/xiangshan/backend/vector/Exu.scala:154-167
    mgu.in.data.mask := Fill(vlenb, context.ctrl.vm.get) | context.data.v0.get
    ...
    mgu.in.data.oldVd := context.data.src(2).toByteVec
    mgu.in.data.vd := vd.toByteVec

yunsuan/src/main/scala/yunsuan/vector/v2/MergeUnit.scala:66-81
    activeMask = bodyMask & maskEn
    ...
    resTmp(i) := Mux(agnosticMask(i), 0xff, oldVd(i))
    out.res(i) := Mux(activeMask(i), vd(i), resTmp(i))
```

For ordinary masked operations, the outer mask merge is correct. For `vmerge`, however, `mask=0` selects `vs2`; it does not mean "retain old `vd`". `VMove` performs that selection, but `MergeUnit` then treats the same `mask=0` as inactive and chooses `oldVd`.

The all-zero mask result is the key observation: if the only problem were the `v0` zeroing in the issue path, the all-zero mask case would still be expected to select `vs2`; the fact that the old `vd` is retained points to the outer merge step. Even after fixing factor 1, sparse-mask elements with mask=0 would still take `oldVd` instead of `vs2`.

Possible fix direction: special-case `vmerge` in the outer merge path, for example by ensuring the mask passed to `MergeUnit` marks all body bytes active after `VMove` has performed the vmerge selection, or by letting `MergeUnit` bypass mask-based old/new selection for `vmerge` while retaining tail handling. The exact fix should be reviewed by the RTL maintainers. No matching known public issue or open PR was found for this second, outer-mask step at the time of review.

AI assistance: the report text and RTL analysis were prepared with the DeepSeek Harness agent.
