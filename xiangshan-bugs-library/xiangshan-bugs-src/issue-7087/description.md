### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v2

### Describe the bug

Kunminghu-v2 does not apply the selected `mcontrol6.match` comparison to vector memory operations routed through the unit-stride trigger path. That path instead performs only an equality-style comparison between the accessed 16-byte chunk and `tdata2`, followed by a byte-mask lookup. 

As a result, unit-stride `VLE32.V` and `VSE32.V` accesses show both false negatives and false positives:

- `match=GE`, `tdata2=TARGET-16`: the trigger is missed even though all accessed bytes are greater than the threshold.
- `match=LT`, `tdata2=TARGET+32`: the trigger is missed even though all accessed bytes are below the threshold.
- `match=LT`, `tdata2=TARGET`: the trigger fires even though no accessed byte is less than the threshold.

The same comparator is also reached by some non-unit-stride indexed vector operations. In `LoadUnit` and `StoreUnit`, a vector access described as misaligned within a 16-byte block contributes to `is128bit`; that value is later used as `isVectorUnitStride`. A `VLUXEI8.V` or `VSUXEI8.V` at `BUF+2` can therefore enter the equality-only path and lose GE/LT semantics, while the corresponding aligned indexed access uses the general trigger comparator and passes. 

The failing program checks the programmed trigger index, `tdata1` mode/type/match bits and `tdata2` readback before issuing the vector access. The failures are therefore not caused by an unsupported or WARL-modified trigger configuration.

### Expected behavior

The architectural basis is the ratified [RISC-V Sdtrig 1.0 specification](https://docs.riscv.org/reference/debug/Sdtrig.html), together with the ratified [RISC-V Vector 1.0 memory-access definition](https://docs.riscv.org/reference/isa/unpriv/v-st-ext.html):

- `mcontrol6.match=2` selects an unsigned greater-than-or-equal address comparison.
- `mcontrol6.match=3` selects an unsigned less-than address comparison.
- A combined memory access, including a vector load or store, is matched as the individual memory accesses it contains.
- These cases program and read back `uncertainen=0`, so the trigger may match only when the implementation can determine that the requested comparison is true.

For the test's 16-byte access range `[TARGET, TARGET+16)`, GE with `tdata2=TARGET-16` and LT with `tdata2=TARGET+32` must raise a breakpoint. LT with `tdata2=TARGET` must not raise one. EQ with `tdata2=TARGET` is retained as a positive control and must raise a breakpoint.

The indexed-vector cases have the same expected comparison semantics. Whether an internal pipeline classifies an access as 128-bit or misaligned must not change the architectural `mcontrol6.match` operation.

### Environment

- Repo
  - XiangShan commit id: `1fd6f2574`
  - Configuration: `KunminghuV2Config`, one active hart, SimTop emulator, reset vector `0x80000000`, Verilator seed 1.
  - NEMU commit id (if difftest failed with NEMU): `b4bc1300`


### To Reproduce

The smallest failing case is `VUSTM01`; `VUSTM07` is its EQ positive control. After extracting the retained archive, run the same emulator build as follows, substituting the extracted and runtime paths if necessary:

```bash
CASE=VUSTM01
CASE_ROOT="$PWD/kunminghu-v2-risk-hunt-20261129/cases"
SIM="$PWD/output/kunminghu-v2-mmu-difftest/runtime/emu"
BOOT="$PWD/output/kunminghu-v2-mmu-difftest/runtime/boot.bin"

timeout --signal=TERM --kill-after=5s 180s "$SIM" \
  -i "$CASE_ROOT/$CASE/case.elf" \
  "--flash=$BOOT" --ram-size=256MB \
  --max-cycles=30000 --max-instr=4096 --no-squash --seed=1 \
  --dump-commit-trace --log-begin=0 --log-end=30000 --no-diff
```

These self-checking ELFs intentionally spin at either a success or a named failure label. The terminal PC, not the emulator process return code, determines the result.

Representative results:

| Case | Access and trigger | Architectural expectation | Tested RTL result |
| --- | --- | --- | --- |
| `VUSTM01` | `VLE32.V`, GE, `TARGET-16` | Breakpoint | Missed; failure PC `0x800002a0` |
| `VUSTM03` | `VLE32.V`, LT, `TARGET` | No breakpoint | False breakpoint; failure PC `0x80000260` |
| `VUSTM04` | `VSE32.V`, GE, `TARGET-16` | Breakpoint | Missed; store executes; failure PC `0x800002a0` |
| `VUSTM07` | `VLE32.V`, EQ, `TARGET` | Breakpoint | Control passes at `0x80000288` |

Across the complete unit-stride matrix, all six GE/LT cases (`VUSTM01-06`) pass the NEMU reference self-check and fail on the tested RTL; both EQ controls (`VUSTM07-08`) pass with DiffTest enabled.

The secondary indexed-vector path is represented by `VSITRG04`: a misaligned `VLUXEI8.V` GE case passes the NEMU reference but the tested RTL misses the breakpoint and reaches failure PC `0x800002a0`. The otherwise-equivalent aligned control `VSITRG07` passes with DiffTest enabled. The remaining indexed GE/LT variants and their logs are retained in the evidence archive rather than repeated here.

### Additional context

#### Root cause in the current source

At the latest reviewed commit, [`BaseTrigger`](https://github.com/OpenXiangShan/XiangShan/blob/3624cdcaa6e8db6f969120fb983d800a2d9005d7/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala#L216-L229) explicitly routes `isVectorUnitStride` through `highBitsEq` and a byte mask. [`MemTrigger.highBitsEq`](https://github.com/OpenXiangShan/XiangShan/blob/3624cdcaa6e8db6f969120fb983d800a2d9005d7/src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala#L275-L280) compares only equality above the low mask bits and does not inspect `matchType`. By contrast, the adjacent CBO comparator handles EQ, GE and LT separately.

The secondary affected path is visible where [`LoadUnit`](https://github.com/OpenXiangShan/XiangShan/blob/3624cdcaa6e8db6f969120fb983d800a2d9005d7/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala#L731-L734) and [`StoreUnit`](https://github.com/OpenXiangShan/XiangShan/blob/3624cdcaa6e8db6f969120fb983d800a2d9005d7/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala#L185-L188) fold the misalignment condition into the 128-bit classification. That classification is later exposed to the trigger block as unit-stride state in [`LoadUnit`](https://github.com/OpenXiangShan/XiangShan/blob/3624cdcaa6e8db6f969120fb983d800a2d9005d7/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala#L1157-L1160) and [`StoreUnit`](https://github.com/OpenXiangShan/XiangShan/blob/3624cdcaa6e8db6f969120fb983d800a2d9005d7/src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala#L348-L351).

A repair should preserve byte-mask handling for a multi-byte vector access while applying the selected EQ/GE/LT comparison to the actual accessed-byte set. It should also avoid deriving the architectural unit-stride classification from an internal 128-bit/misalignment transport flag. No repaired RTL result is included in this report.
