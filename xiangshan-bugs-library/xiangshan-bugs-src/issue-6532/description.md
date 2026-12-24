Use `isFmul` instead of `useMUL` so `src2` NaN-boxing is
validated for FMA operations while remaining ignored for `fmul`.
