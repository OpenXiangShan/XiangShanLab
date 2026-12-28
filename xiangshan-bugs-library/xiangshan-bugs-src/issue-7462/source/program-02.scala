// https://github.com/OpenXiangShan/XSCache/blob/5a6ef527d87d05c90dce44ca86815b1c29ee4dd7/src/main/scala/coupledL2/MSHR.scala#L416-L421
    oa.memAttr := MemAttr(
      cacheable = true.B,
      allocate = !release_valid2 || !isEvict && !cmo_cbo,
      device = false.B,
      ewa = true.B
    )
