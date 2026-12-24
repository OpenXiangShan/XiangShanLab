latchVaddr is updated in s_tlb_req, but the trigger registers were enabled in the same cycle and captured results for the previous address. This could miss a trigger or report a stale match.

Update both debug-mode and breakpoint results every cycle with RegNext. The s_wait_tlb_resp state lets results for the updated address reach the registers before s_pm consumes them.
