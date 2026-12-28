     def isSoftPrefetch: Bool = {
       fuType === FuType.alu && fuOpType === ALUOpType.or && selImm === SelImm.IMM_I && ldest === 0.U
     }
