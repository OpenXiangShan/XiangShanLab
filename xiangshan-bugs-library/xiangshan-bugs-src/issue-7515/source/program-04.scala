  val triggerAction = Mux(isScalar && isUnalignTail, TriggerAction.None, storeTrigger.io.toLoadStore.triggerAction)
