ITTAGE stores VAddrBits target bits, while the frontend keeps an extra guard bit for instruction address checks. The provider and alternate provider paths currently prepend the predicting PC's guard bit rather than deriving it from the predicted target.

For an indirect jump between the lower and upper canonical address ranges, the source PC and destination require different guard bits. Reusing the source guard produces a non-canonical predicted fetch address even when the stored target is canonical. Unconditionally sign-extending the target is also incorrect for VS Bare with Sv48x4: bit 49 is part of the unsigned GPA and must not be copied into guard bit 50.

Derive a target extension control in Frontend from the instruction privilege and active first-stage translation mode. Use satp for non-virtualized S/U-mode fetches and vsatp for virtualized fetches, and propagate the control through Predictor and Composer.

Reconstruct both ITTAGE provider targets with their own high bit when Sv39/Sv48 translation is active, and prepend zero otherwise, including M-mode and Bare fetches. Leave the FTB base target unchanged.
