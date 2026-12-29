   // S1: loadTrigger runs unconditionally on fullva (no gate on !isUnalignTail)
   loadTrigger.io.fromLoadStore.vaddr := fullva(VAddrBits - 1, 0)
   ...
   val triggerAction = Mux(noQuery, TriggerAction.None, loadTrigger.io.toLoadStore.triggerAction)
   val bp = TriggerAction.isBreakpoint(triggerAction)

   // Unalign tail injected back to S0 with synthetic 16B-aligned boundary address & noQuery = false
   unalignTail.entrance := LoadEntrance.unalignTail.U
   unalignTail.vaddr := ((vaddr >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   unalignTail.fullva := ((in.fullva >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   ...
   unalignTail.noQuery.get := false.B
