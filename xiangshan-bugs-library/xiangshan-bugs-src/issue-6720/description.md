The frontend uses a 51-bit guarded PC, where bit 50 represents the address
guard or arithmetic carry.

The real guard bit was truncated in several PC paths and later reconstructed
with `SignExt` from bit 49. This is incorrect for VS Bare / Sv48x4 addresses:
bit 49 is a valid GPA bit and must not be copied into bit 50.

As a result:

- fall-through generation could add a false bit 50 and produce an invalid
  next fetch address;
- RAS recovery could store the reconstructed bit 50 and eventually propagate
  it into the architectural `mepc`.

To fix: 

Preserve the original PC guard bit through the BPU, IFU, CFI, and RAS paths, and perform fall-through and prediction-target reconstruction at guarded-PC width so bit 50 comes only from the propagated guard bit or a real arithmetic carry.
