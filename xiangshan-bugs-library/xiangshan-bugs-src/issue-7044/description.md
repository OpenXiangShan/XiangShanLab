Use the DTLB response fullva for load and store address triggers so tagged pointers match the effective address watched by the debugger. Ignore the load comparator on noQuery requests, which may have no DTLB response. When merging a split load, send the trigger action from the same half as the exception to both the ROB and the load queue.

Pass the store hardware prefetch flag into MemTrigger so that prefetches cannot report a store trigger match.

For LR/SC and AMOs, compare fullva in the DTLB response cycle and use the registered match in s_pm. Trigger and misalignment exits take one extra cycle and still bypass PMP fault updates and the DCache; the normal path gains no cycle. No extra address register is needed.

Fixes: https://github.com/OpenXiangShan/XiangShan/issues/6972
