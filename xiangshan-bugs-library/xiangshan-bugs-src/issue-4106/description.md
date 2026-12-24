https://github.com/OpenXiangShan/XiangShan/pull/4103 This `pr` causes the actual number of valid items in the `mergebuffer` to decrease.
This `pr` tries to offset the performance loss by increasing `VlMergeBufferSize`.

---

**However, it may not really be needed, so please consider whether you need to merge this modification.**

