### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the AI use requirements, manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v2

### Describe the bug

The PLIC uses only the low bits of the ID that software writes to the claim/complete register. If software completes an interrupt ID that does not exist, the write can therefore complete another source. In our test, source 1 was claimed and then the ID 129 was written. This completed source 1, and the next claim returned source 1 again although its handler had not completed it.

The PLIC comes from the rocket-chip submodule (`46f1efefa`). `Plic.scala` keeps `log2Ceil(nDevices+1)` bits of the written word and looks up the enable bit with the shortened value ([lines 294-295](https://github.com/OpenXiangShan/rocket-chip/blob/46f1efefa1ff431bffe3262e4830bc50316842f4/src/main/scala/devices/tilelink/Plic.scala#L294-L295)):

```scala
completerDev := data.extract(log2Ceil(nDevices+1)-1, 0)
completer(i) := valid && enableVec0(i)(completerDev)
```

In the simulated `MinimalConfig` only 7 bits are used, so 128 + 1 and 1024 + 1 both complete source 1.

The effect is limited. The shortened ID only reaches a source that is enabled for the same target, and only software that writes a wrong ID sees it.

We have also reported this to the original project in chipsalliance/rocket-chip#3894, where the fix is still open. The two lines are the same in the submodule commit that `kunminghu-v3` uses now (`905f59a35`), but we have not run `kunminghu-v3`.

### Expected behavior

The completion is ignored if the ID does not exist, and the next claim returns 0 because source 1 is still being serviced.

The RISC-V PLIC specification says: "If the completion ID does not match an interrupt source that is currently enabled for the target, the completion is silently ignored."

### Environment

- Hardware
  - Memory (GB): 376
- Software
  - Operating system: Ubuntu 24.04.4 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3
  - verilator version: Verilator 5.054 2026-11-01
- Repo
  - XiangShan commit id: `e1a63206e` (the only later commit on the branch, `a959ea7f3`, updates difftest and ready-to-run)
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig -j4`
  - Run command: `./build/emu --no-diff -i plus128.bin -C 60000`

### To Reproduce

The program raises external source 1 with the interrupt generator of the simulation. It claims the interrupt, writes an ID to the claim/complete register and claims again. The source stays high, so the second claim returns it only if the write has completed it. The two claims are printed as two digits.

| ID written | output | expected |
|---|---|---|
| nothing | `10` | `10` |
| 1 | `11` | `11` |
| 65 | `10` | `10` |
| 129 | **`11`** | `10` |
| 1025 | **`11`** | `10` |

```bash
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64 -nostdlib -Wl,-Ttext=0x80000000 -DOFF=128 plic_completion_id.S -o plus128.elf
riscv64-unknown-elf-objcopy -O binary plus128.elf plus128.bin
./build/emu --no-diff -i plus128.bin -C 60000
```

`OFF` is added to the claimed ID: 0, 64, 128 or 1024. Without `OFF`, nothing is written. Source 65 exists in this configuration but is not enabled, so this completion is ignored correctly.

<details><summary>plic_completion_id.S</summary>

```asm
# XiangShan simulation SoC: raise external source 1 through the interrupt generator, claim it, complete it with ID+OFF,
# claim again. The source stays high, so the second claim returns it only if the write completed it.
# Prints two characters: the first and the second claim as '0' + ID.
  .option norvc
  .globl _start
_start:
  csrw mie, zero
  li s0, 0x3c000000
  li s1, 0x3c200000
  li s2, 0x40070000
  li s3, 0x40600000
  li t0, 1
  sw t0, 4(s0)
  sw t0, 8(s0)
  li t1, 0x3c002000
  li t0, 2
  sw t0, 0(t1)
  sw zero, 0(s1)
  li t0, 1
  sw t0, 0(s2)
  fence iorw, iorw
  li t2, 3000
1:addi t2, t2, -1
  bnez t2, 1b
  lw a1, 4(s1)
#ifdef OFF
  li t0, OFF
  add t0, t0, a1
  sw t0, 4(s1)
#endif
  fence iorw, iorw
  li t2, 1000
2:addi t2, t2, -1
  bnez t2, 2b
  lw a2, 4(s1)
  addi t0, a1, 48
  sw t0, 4(s3)
  addi t0, a2, 48
  sw t0, 4(s3)
  li t0, 10
  sw t0, 4(s3)
  fence iorw, iorw
  li a0, 0
  .word 0x5006b
3:j 3b
```

</details>

### Additional context

A possible fix is to require that the upper bits of the written word are zero:

```scala
completer(i) := valid && enableVec0(i)(completerDev) && (data >> log2Ceil(nDevices+1)) === 0.U
```

We have not built XiangShan with this change. In chipsalliance/rocket-chip#3894 we tested the same change in the generated Verilog of a BOOM configuration, and the wrong completions were ignored there.
