  io.out.bits.res.redirect.get match {
    case redirect =>
      redirect.valid := io.out.valid && isMisPred
      ...
      redirect.bits.fullTarget := addModule.io.target
      ...
      redirect.bits.backendIAF := false.B
      redirect.bits.backendIPF := false.B
      redirect.bits.backendIGPF := false.B
  }
