NC loads return through LoadUnit without querying the TLB. Their exception reports could overwrite a valid exception-buffer entry with stale TLB response metadata.

Carry fullva, vaNeedExt, isHyper, gpaddr and isForVSnonLeafPTE from UncacheEntry through LoadUnit S0 and preserve them in S1. Keep both existing exception reporting paths enabled.
