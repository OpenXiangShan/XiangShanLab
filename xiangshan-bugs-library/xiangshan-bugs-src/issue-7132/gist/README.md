# XiangShan ICacheMainPipe: data-array ECC check skipped on s1 stall

Files for the issue report (`kunminghu-v3` `3c75c53c90d86bcff671db46bfe981d3d2845c6f`).

- `f1.S`, `link.ld`: bare-metal full-core `XSTop` reproducer using `ICacheCtrlUnit` (`0x38022080` / `0x38022088`) and `BusErrorUnit` (`0x38010000`).
  - `-DVAR=0`: both cache lines warm (`s1` does not stall) -> `mcause = 19` (`0x13`), `a0 = 0`, BEU `accrued = 1`
  - `-DVAR=1`: line 0 cold, line 1 warm with `DataArray` ECC injected (`s1` stalls waiting for MSHR) -> `mcause = 0`, `a0 = 1`, BEU `accrued = 0`
  - `-DVAR=2`: control (both lines warm, no ECC injection) -> `mcause = 0`, `a0 = 1`, BEU `accrued = 0`
- `xstop_runs.log`: full-core `XSTop` simulation output for `VAR=0`, `1`, `2`.
- `F1Top.scala`, `AuditCfg.scala`, `tb.cpp`: standalone Chisel/Verilator harness around `ICacheMainPipe` (`DefaultConfig`) testing `ifuReady` backpressure (`ifu_stall=0,1,3`) and cross-line miss+hit (`cross_miss_hit`) at `3c75c53c90d8`.
- `icache_mainpipe_3c75c53c90.log`: `ORIG` vs `FIX` output of the standalone `ICacheMainPipe` run.
- `icache-ecc-stall-fix.patch`: minimal fix tested in `FIX` (`ICacheMainPipe.scala`).

Testbenches: our own Verilator harnesses around `XSTop` and `ICacheMainPipe` (not `emu`/`difftest`).
