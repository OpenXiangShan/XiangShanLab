A VLS exception redirect interacts with two kinds of consumers that need different flush levels:

1. After the flush, residual vector-store entries of the faulting instruction may still sit in the StoreQueue waiting to be drained. Flushing them away with the same robIdx loses those store side effects, so the redirect level for SQ recovery (and StoreMisalignBuffer) must be relaxed to `flushAfter`.
2. The ExceptionBuffers, however, must not use `flushAfter`: their address record carries the same robIdx as the redirect, so without self-flush a stale entry survives and pollutes the `mtval`/`stval` of a later same-direction fault.

Fixes #6399, #6482, #6540
