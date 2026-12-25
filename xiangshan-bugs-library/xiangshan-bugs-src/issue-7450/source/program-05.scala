  private val s1_sramMetaInfo = VecInit(fromMeta.entries.map { portEntries =>
    val waymask       = getWaymask(s1_pTag, portEntries)
    val selectedEntry = Mux1H(waymask, portEntries)

    val info = Wire(new MetaInfo)
    info.waymask     := waymask
