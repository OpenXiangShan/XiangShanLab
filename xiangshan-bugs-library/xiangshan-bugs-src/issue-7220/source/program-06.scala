   toRob.exceptionVec  := this.exceptionVec
   toRob.lqIdx         .foreach(x => x := 0.U.asTypeOf(x))
   toRob.sqIdx         .foreach(x => x := 0.U.asTypeOf(x))
   toRob.trigger       .foreach(x => x := 0.U.asTypeOf(x))
