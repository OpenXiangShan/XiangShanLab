When two virtual addresses map to the same physical page, an older store through `VA1` followed by a younger store through `VA2` can be followed by a load through `VA1`. The StoreQueue may select the older store using virtual-address matching and fail to detect the younger store's physical-address match, causing the load to forward stale data instead of the younger store's value.

reported in #6690
