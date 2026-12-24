./xs_nc +bin=repro_bug3.bin +tohost=8000f000 +max_cycles=2000000
# Core  0's Commit SHA is: 3c75c53c90, dirty: 0
# TOHOST c=9211 value=0x3 (via committed store addr=8000f000 mask=ff)
# RESULT FAIL tohost=0x3 fail_code=1 cycles=9212 commits=54

./xs_nc +bin=repro_bug3_ctrl_pma.bin +tohost=8000f000 +max_cycles=2000000
# RESULT PASS tohost=0x1 fail_code=0 cycles=9145 commits=55

./xs_nc +bin=repro_bug3_ctrl_even_rs1.bin +tohost=8000f000 +max_cycles=2000000
# RESULT PASS tohost=0x1 fail_code=0 cycles=9211 commits=55

spike --isa=rv64gc_svpbmt --priv=msu -m0x80000000:0x400000 repro_bug3.elf
# exit status 0
