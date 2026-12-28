  val iommu = Option.when(enableIommu)(LazyModule(new IommuLazy))
  if (enableIommu) {
    iommu.get.slaveNode := AXI4IdIndexer(iommu.get.slaveIdBits) := dmac.masterNode
    iopmp.slaveNodes(0) := iommu.get.masterNode
  } else {
    iopmp.slaveNodes(0) := dmac.masterNode
  }
  deviceMemXbar := iopmp.masterNodes(0)
  iommu.foreach(i => deviceMemXbar := i.dsMasterNode)
