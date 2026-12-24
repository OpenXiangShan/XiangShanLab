A speculative load can issue an AcquireBlock with NtoB before a same-line store reaches the MissQueue. The allocating pipe-target merge path currently accepts that store after the Acquire is already owned by the fabric, changing the MSHR request to write without upgrading the issued permission.

This produces a write + toB response, which is insufficient for the merged store. The data array receives the correct merged data, but the coherence metadata is written as Nothing. A later load misses again and observes stale data.
