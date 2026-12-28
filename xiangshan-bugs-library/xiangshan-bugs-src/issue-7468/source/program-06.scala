    // IOMMU translated AXI master -> IOPMP.
    master.aw.valid := bb.io.iommu_mst.awvalid
    master.aw.bits.id := bb.io.iommu_mst.awid
    master.aw.bits.addr := bb.io.iommu_mst.awaddr
    ... // awatop omitted

    // IOMMU downstream/page-table-walk AXI master -> memory crossbar.
    ds.aw.valid := bb.io.iommu_ds.awvalid
    ds.aw.bits.id := bb.io.iommu_ds.awid
    ds.aw.bits.addr := bb.io.iommu_ds.awaddr(47, 0)
    ... // awatop omitted
