# Comments for #4120

## cebarobot @ 2025-01-05T11:13:46Z

After modifying PMP configurations, `SFENCE.VMA` and `HFENCE.GVMA` instructions **are required** on XiangShan, as it implements page-based virtual memory.

There is a statement in _RISC-V Privileged Architecture Manual / Machine-Level ISA / Physical Memory Protection / Physical Memory Protection and Paging_:

> ... when the PMP settings are modified, M-mode software must synchronize the PMP settings with the virtual memory system and any PMP or address-translation caches. This is accomplished by executing an SFENCE.VMA instruction with rs1=x0 and rs2=x0, after the PMP CSRs are written. ...
> 
> If page-based virtual memory is not implemented, memory accesses check the PMP settings synchronously, so no SFENCE.VMA is needed.

There is supplementary explanation in changes log about "page-based virtual memory is not implemented":

> PMP changes require an SFENCE.VMA on any hart that implements page-based virtual memory, even if VM is not currently enabled.


## Tang-Haojin @ 2025-01-05T11:19:22Z

A complementary explanation: NEMU does not have detailed structures like ICache or TLB, so it is really hard to align NEMU with XS in such circumstances :(
