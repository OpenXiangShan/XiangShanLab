   // S1: storeTrigger runs unconditionally on fullva (no gate on !isUnalignTail)
   storeTrigger.io.fromLoadStore.vaddr := fullva(VAddrBits - 1, 0)
   ...
   val triggerAction = storeTrigger.io.toLoadStore.triggerAction
   val bp = TriggerAction.isBreakpoint(triggerAction)

   // Unalign tail injected back to S0 with synthetic 16B-aligned boundary address
   unalignTail.entrance := StoreEntrance.unalignTail.U
   unalignTail.vaddr := ((vaddr >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
   unalignTail.fullva := ((fullva >> DCacheVWordOffset) + 1.U) << DCacheVWordOffset
