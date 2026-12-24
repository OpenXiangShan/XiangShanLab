A retired store can remain in EnterSbufferQueue when CBO.zero enters writeZero. Using the FIFO output handshake lets that older store advance the CBO state machine before the zero-write request has been enqueued.

Transition to flushSb on the FIFO input handshake instead, so the current CBO.zero request must be accepted first. The existing flushSb checks then wait for both EnterSbufferQueue and Sbuffer to drain before writeback.
