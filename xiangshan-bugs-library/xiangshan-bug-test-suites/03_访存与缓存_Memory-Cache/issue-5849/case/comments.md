# Comments for #5849

## weidingliu @ 2026-04-23T09:41:15Z

Thank you for your report!

We had tests `cross16b_double_deq.bin` in #5855 , and we didn't reproduce the issue. We believe the issue has been resolved.

Run command: `./build/emu -i cross16b_double_deq.bin -C 50000 --diff ./ready-to-run/riscv64-nemu-interpreter-so`
