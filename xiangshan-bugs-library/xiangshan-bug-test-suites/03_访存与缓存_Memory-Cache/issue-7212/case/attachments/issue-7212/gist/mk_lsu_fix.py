#!/usr/bin/env python3
"""Patch elaborated LoadUnitS3.sv and StoreUnitS3.sv so split unaligned accesses
raising loadAddrMisaligned / storeAddrMisaligned select the unaligned head's
fullva and vaNeedExt (matching NewLoadUnit.scala:1449 and NewStoreUnit.scala:769 fix)."""
import sys
from pathlib import Path

d = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")

ld_p = d / "LoadUnitS3.sv"
ld = ld_p.read_text()
old_ld = """  wire [63:0] exceptionFullva =
    _exceptionVec_WIRE_0 ? io_unalignConcat_bits_fullva : io_pipeIn_bits_fullva;"""
new_ld = """  wire [63:0] exceptionFullva =
    (_exceptionVec_WIRE_0 | io_unalignConcat_valid & exceptionVec_4)
      ? io_unalignConcat_bits_fullva
      : io_pipeIn_bits_fullva;"""
assert ld.count(old_ld) == 1
ld_p.write_text(ld.replace(old_ld, new_ld, 1))

st_p = d / "StoreUnitS3.sv"
st = st_p.read_text()
old_st = """    .io_in_bits_fullva
      (headHasException ? io_unalignConcat_bits_fullva : io_pipeIn_bits_fullva),
    .io_in_bits_tlbException_vaNeedExt
      (headHasException
         ? io_unalignConcat_bits_tlbException_vaNeedExt
         : io_pipeIn_bits_tlbException_vaNeedExt),"""
new_st = """    .io_in_bits_fullva
      ((headHasException | io_unalignConcat_valid & io_pipeIn_bits_uop_exceptionVec_6)
         ? io_unalignConcat_bits_fullva
         : io_pipeIn_bits_fullva),
    .io_in_bits_tlbException_vaNeedExt
      ((headHasException | io_unalignConcat_valid & io_pipeIn_bits_uop_exceptionVec_6)
         ? io_unalignConcat_bits_tlbException_vaNeedExt
         : io_pipeIn_bits_tlbException_vaNeedExt),"""
assert st.count(old_st) == 1
st_p.write_text(st.replace(old_st, new_st, 1))
print("Patched LoadUnitS3.sv and StoreUnitS3.sv")
