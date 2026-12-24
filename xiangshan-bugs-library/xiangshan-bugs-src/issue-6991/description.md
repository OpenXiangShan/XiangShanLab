Fixes #6976.

This PR fixes three issues in the kunminghu-v2 StoreQueue. 

1. Issue: A self-flushed store is not cancelled while `vecExceptionFlag` is valid. Fix: `needCancel` always uses `needFlush`, since VLS exception redirect is already flushAfter for the SQ.
2. Issue: A CMO with a denied/corrupt response re-enters the mmio FSM. Fix: Clear `pending(deqPtr)` when `cmoOpReq` fires.
3. Issue: `noPending` stays false after an NC/IO `cbo.zero`, so `wfiSafe`/`cpu_halt` never rise. Fix: Set `noPending` on every non-NC uncache response.

Co-authored-by: @Sipym <1983156733@qq.com>
