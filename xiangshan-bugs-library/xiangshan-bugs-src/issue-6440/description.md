VL-writing uops allocate their destination from the dedicated VL free list and carry it in pdestVl. The generic pdest belongs to the normal integer/floating-point/vector destination path and can be unrelated or zero for a vlWen uop, so using it to update the Difftest VL RAT records an incorrect mapping.

Propagate pdestVl through the Difftest rename update payload and use it exclusively when updating vlRat. The VL RAT has one fixed logical entry, vl0, so its update is selected by vlWen rather than the generic ldest.
