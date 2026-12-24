The frontend and MemBlock currently observe CSR changes with different latencies. The frontend flushes its TLB after three cycles, while MemBlock flushes after four cycles because its tlbCsr path contains one extra RegNext.

This one-cycle mismatch allows an old-epoch PTW request to cross the TLB flush boundary. In virtualized checkpoint workloads, the PTW filter can then overflow its in-flight counter and trigger the "inflight should be no more than Size" assertion.

Remove one RegNext from the MemBlock CSR path so both TLB flush paths have the same latency. Keep the sfence path unchanged because its latency is already aligned.
