     io.exception.bits.isPcBkpt := RegEnable(
       exceptionDataRead.bits.exceptionVec(ExceptionNO.EX_BP) && (
         exceptionDataRead.bits.isEnqExcp ||
         exceptionDataRead.bits.trigger === TriggerAction.None
       ),
       exceptionHappen,
     )
