  val triggerAction = Mux(noQuery || (accessType.isScalar() && isUnalignTail), TriggerAction.None, loadTrigger.io.toLoadStore.triggerAction)
