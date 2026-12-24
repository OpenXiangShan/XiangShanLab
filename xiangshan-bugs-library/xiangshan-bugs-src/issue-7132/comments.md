# Comments for #7132

## ngc7331 @ 2026-12-04T10:52:23Z

Thanks, I'll fix this. The proposed `s1_sramDatasHold` fix is too expensive, I'll move the check from s2 to RegNext(s1) and HoldBypass the result instead.
