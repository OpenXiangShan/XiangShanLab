CMOUnit currently derives `channel_sel` from `RegNext(io.req.fire)`, so the
selected channel is valid for only one cycle after a CMO request is accepted.

If the selected TL-A channel is backpressured or blocked by WFI, the CMO
request remains in `s_sreq` while `channel_sel` returns to channel 0. A
request mapped to channel 1 can then be demuxed and accepted by channel 0,
even though its address still belongs to channel 1. This can trigger TL
visibility violations and route the request to the wrong downstream channel.

This issue predates the speculative-miss path; per-channel acquire priority
cannot prevent it because channel demultiplexing occurs before arbitration.

The fix latches the selected channel when the CMO request is accepted and
holds it throughout `s_sreq`, until the A-channel handshake completes. The
change also covers backpressure and WFI stalls.
