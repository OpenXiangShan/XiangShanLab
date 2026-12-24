This PR fixed two bugs: 

1. If amo instruction try to access unaligned address/non-PMA region, it should raise `*accessFault`.
2. cache error should no persisted
