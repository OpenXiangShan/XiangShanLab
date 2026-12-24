   op match {
     case _: VecMemWhole | _: VecIntS2DVWholeMvPattern => y
     case _: VecConfigInstPattern | _: ScaMultUopInstPattern => dc
     case _ => n
   }
