This Pr
1. rename valids/needWrite to shadowValid/dirty
2. WriteBuffer overwrites on full, the write interface is changed from DecoupledIO to ValidIO, and ABTB, ITTAGE, MBTB, and TAGE counters are updated accordingly
3. a write hit sets the slot to dirty, but within the same cycle, after the SRAM latches that slot, a subsequent unconditional assignment clears the dirty bit. 
    - The SRAM latches old data A
    - A new request in the same cycle updates the shadow register to B and sets the dirty bit
    - The dequeue logic then clears the dirty bit
    - Result: B remains in the shadow register but is never written back to the SRAM
