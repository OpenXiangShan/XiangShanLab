cbo (except Zicbop) need numWB of 2.

RISC-V CMO Cache Block Operations:
Zicbom: Cache Management, clean+flush+inval
Zicboz: Block Zero, zero
Zicbop: Software Prefetch, I,R,W                                                     

In XiangShan's CboInstrPattern includes Zicbom and Zicboz need numWb of 2:
CboIInstPattern | cbo.inval | Zicbom
CboCFInstPattern | cbo.clean、cbo.flush | Zicbom
CboZInstPattern | cbo.zero | Zicboz

First writeback in StdUnit, Second writeback in StoreQueue.
