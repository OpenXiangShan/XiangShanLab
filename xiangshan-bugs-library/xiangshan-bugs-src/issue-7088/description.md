* Check free-list capacity only when the rename group requests a register from that list. This prevents unnecessary stalls and incorrect TopDown attribution.
* Gate normal allocation with canOut so a list cannot consume registers while another list is walking.
* Count VL-only walks as recovery and report VL stalls separately from vector register stalls.
* Refactor `CompressUnit` to compute ROB entry and slot masks directly in physical lane order instead of gathering into token space and muxing back to lanes. Functional behavior is unchanged; lane classification, `tokenStart`, and the parallel-prefix `pairStatePrefix` / `tokenIsSecondAtStart` logic stay the same.
* Remove `tokenIdOfInstr` (`PopCount(tokenStart) - 1`), the serial `simpleCont` chain (`tokenMaskFromStart`), the token-indexed vectors (`token*`), and the final `entry*ByToken` muxes.
* Compute three lane-level relations directly from lane boundaries:
  * `sameToken(i, j)` checks whether all lanes in `[min(i, j), max(i, j)]` are `simpleVec` (for `i != j`), since only adjacent simple instructions span multiple lanes.
  * `secondAtLane(i)` uses a backward `PriorityMux` to the nearest `tokenStart` so continuation lanes inherit their token start's `tokenIsSecondAtStart`.
  * `sameEntry(i)(j)` inspects `tokenStart` in `(lo, hi]`: two valid lanes share an entry iff no token starts between them (`!anyStart`), or there is a single non-solo start (`!anySolo && !multiple`) while `pairStatePrefix(lo)._2` is open. Invalid lanes and simple continuations do not change the pair state, and invalid lanes are later masked out by `validVec` / `actualMaskBits`.
* Derive `former` and `latter` slot masks directly per lane from `sameEntry(i)`, `same(i)`, and `secondAtLane(i)`, then compute the remaining entry outputs (`entryPairType`, `complexSlotHasDest`, `noCompressReason`, etc.) directly from `former`, `latter`, and `members`.
* Compute `isEntryHeadLane` and `isEntryTailLane` directly from `sameEntry(i) & actualMaskBits`, bypassing `secondAtLane`, `sameToken`, and `former`/`latter` to shorten the path into ROB pointer allocation in `Rename`.

<img width="1332" height="869" alt="8e1d9d5f56abb6fa0eff86ee58d6daa4" src="https://github.com/user-attachments/assets/7471b372-a43b-46e4-a50c-15c6b1791297" />
