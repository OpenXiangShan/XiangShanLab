# XiangShan `TrapEntryMEvent` / `TrapEntryHSEvent`: `mtval2` / `htval` of an instruction guest-page fault on the first fetch after a guest `satp` write is formatted like a virtual address via `genTrapVA`

Reproducer for `OpenXiangShan/XiangShan` `kunminghu-v3` (`97cca814d9544c914661faabae0d68ea77ebefa3`).

- `hgpf.S`, `link.ld`: bare-metal full-core `XSTop` reproducer (`-DVAR=4` vs `-DVAR=5` control, with optional `-DDELEG` to check `htval` in HS-mode).
  ```sh
  riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax \
    -nostdlib -nostartfiles -static -T link.ld -DVAR=4 hgpf.S -o v4_m.elf
  riscv64-unknown-elf-objcopy -O binary v4_m.elf v4_m.bin
  ```
- `tb_trap_gpa.sv`: standalone Verilator check (`verilator --binary --timing tb_trap_gpa.sv && ./obj_dir/Vtb_trap_gpa`).
- `fix.diff`: minimal fix in `TrapEntryMEvent.scala` and `TrapEntryHSEvent.scala` using `tval2 >> 2` directly for `mtval2` / `htval`.
