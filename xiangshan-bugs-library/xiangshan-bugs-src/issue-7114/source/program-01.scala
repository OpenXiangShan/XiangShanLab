when(wen && waddr === a && !illegal_priv && !illegal_op) {   // :49-50   CSR write through *ireg (map at :264-267)
  r := w(MaskData(r, wdata, wmask))
}
when(fromCSR.seteipnum.valid) {                              // :292-294 an MSI sets its pending bit
  eips(index) := eips(index) | UIntToOH(offset)
}
when(fromCSR.claim) {                                        // :326-330 claim through *topei
  eips(index) := eips(index) & ~UIntToOH(offset)
}
