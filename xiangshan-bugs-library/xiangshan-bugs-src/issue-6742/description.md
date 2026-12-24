Hi!

`StoreUnitS1` reads the pointer-masked address from the TLB response but keeps the unmasked input address in its stage data. Store and CBO faults therefore write the tagged pointer to `mtval`/`stval`, although pointer masking requires the masked address. This PR copies the TLB address into the stage data, as the load unit already does (`NewLoadUnit.scala:711`).

Tests ran on XSTop MinimalConfig (Verilator) at aa6b520 with this patch. In directed M-mode tests with `mseccfg.PMM=2` (PMLEN=7), store and CBO faults now report the masked address that Spike reports, while loads and AMOs keep their results. In another pointer-masking test, S-mode store page faults now match Spike as well. Across 85 other directed conformance tests, results with and without the patch are identical.

Fixes #6741

Thanks!
Flavien
