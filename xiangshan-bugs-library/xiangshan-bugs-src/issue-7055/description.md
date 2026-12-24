A cross-page store can retire while `StoreMisalignBuffer` still holds its translated upper-page address for `StoreQueue`. If the ROB wraps during that wait, a younger redirect can clear the entry. `StoreQueue` then writes the upper bytes to the physical page following the lower page.

Pass the `StoreQueue `commit pointer to `StoreMisalignBuffer` and allow a redirect to flush the held request only while its store queue entry is uncommitted. This keeps the translated address available until `StoreQueue` consumes it.

Fixes #7028
