When an unaligned load head replays, lqWriteCause selects the S4 head cause while tlb_id and tlb_full still come from the current S3 tail.

Use the same head replay selector for TLB metadata so LRQ receives a consistent replay record and does not wait for an unrelated TLB hint.
