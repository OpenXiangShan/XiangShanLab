# NC fetch, blocked iTLB flush

Build:

```sh
make
```

If the toolchain prefix is not `riscv64-unknown-elf-`:

```sh
make PREFIX=riscv64-unknown-linux-gnu-
```

Run on an emu built with `KunminghuV2Config`:

```sh
emu --no-diff --force-dump-result -C 250000 -i repro.bin
```

UART output:

```text
SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420
BUG_HITS=0000000000000001
```

Then `HIT GOOD TRAP`. `mcause=12`, `mepc=0x10000041e`, `mtval=0x100000420`.
