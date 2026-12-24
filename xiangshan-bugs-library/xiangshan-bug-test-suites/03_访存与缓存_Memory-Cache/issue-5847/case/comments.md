# Comments for #5847

## weidingliu @ 2026-04-23T08:41:51Z

Thank you for your report! 

We had tests `cross16b_off44.bin` and `cross16b_off60.bin` in #5855 . We believe the issue has been resolved.

## weidingliu @ 2026-04-23T09:15:32Z

BTW: I use `CHIConfig` of `XiangShan` to test, I will use `make emu CONFIG=MinimalConfig EMU_THREADS=2 -j$(nproc)` to check whether issue was been resolved.

## weidingliu @ 2026-04-23T09:37:51Z

I had tested `cross16b_off44.bin` and `cross16b_off60.bin` with `MinimalConfig`, I believe the issue has been resolved.
