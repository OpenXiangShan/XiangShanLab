Select the complete CBO opcode instead of ORing it with the base opcode. When CBIE requests inval-to-flush conversion, the OR combined cbo.inval and cbo.flush into cbo.zero and incorrectly cleared the cache block.

Validated S/U-mode reproducers against NEMU, the U-mode self-check with --no-diff, and the M-mode CBO regression.

Fixes #6666

Assisted-by: Codex:GPT-6
