When isForVSnonLeafPTE is set, gpaddr identifies the VS-stage PTE whose G-stage translation faulted. Adding the unit-stride byte offset corrupts the reported guest fault address.

Preserve the incoming gpaddr for these faults and apply addrOffset only when isForVSnonLeafPTE is clear.
