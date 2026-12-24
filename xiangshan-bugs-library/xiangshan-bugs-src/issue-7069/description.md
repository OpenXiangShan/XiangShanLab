The pointer masking fix in #7045 switched AMO trigger comparisons to the
DTLB-provided `triggerVa`. To keep the early exit in the DTLB response cycle,
it also made `canFire` combinational. As a result, address comparison,
trigger chain checks, action selection, and the FSM exit decision all sit
on the same combinational path.

Keep `triggerVa` as the comparison address and restore the `canFire` register.
Every accepted non-miss DTLB response now advances to the existing `s_pm`
state. In the next cycle, `s_pm` selects the trigger action using the
registered match result and decides whether to finish before issuing a
DCache request. A DTLB miss still keeps the FSM in the translation state.

Misaligned accesses also go through `s_pm` so a matching address breakpoint
can take priority. Trigger and misalignment exits preserve the previous
behavior of not adding PMP access faults.

Trigger and misalignment exits take one additional cycle.
