`bankIdx` is now computed from the folded history:
- Previously, the bank was determined solely by the PC, so a given history could only use the 512 set positions within that single bank.
- Now the history participates in both the bank and the set selection, so in theory all 2048 positions across the four banks are usable.

This works well for `astar`, `xalancbmk` and `gobmk`. `libquantum` shows some regression because the new structure is more prone to bank conflicts, we will try to address  this later.
