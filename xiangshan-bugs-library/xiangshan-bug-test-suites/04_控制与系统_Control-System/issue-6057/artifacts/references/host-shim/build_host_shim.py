#!/usr/bin/env python3
"""Build a copy of host libstdc++ with non-TLS EH globals for the static EMU.

The indexed XiangShan EMU is statically linked and calls dlopen() on Spike.
When Spike throws a C++ exception, libstdc++'s __cxa_get_globals() calls
__tls_get_addr() from the ld-linux DSO loaded by the static EMU's dlopen; that
loader has no TLS module state for the DSO, so it returns NULL and the EMU
SIGSEGVs. For single-threaded difftest execution this shim stores the EH
globals in a fixed zero-initialized BSS page instead. The EMU and Spike
reference binary are not modified.
"""

from __future__ import annotations

import argparse
import hashlib
import struct
from pathlib import Path


STANDARD_LIBSTDCXX = Path("/lib/x86_64-linux-gnu/libstdc++.so.6.0.33")
EXPECTED_SHA256 = "a0a19f42e7000e42d63823b037626f771c2ee79be75869aed9bb16b011cc70e1"
GET_GLOBALS_FAST_OFFSET = 0xBA0C0
GET_GLOBALS_OFFSET = 0xBA0E0
EH_GLOBALS_VADDR = 0x27E000
NEW_RW_MEMSZ = 0x12000


def patch_libstdcxx(source: Path, destination: Path) -> tuple[str, str]:
    data = bytearray(source.read_bytes())
    source_sha256 = hashlib.sha256(data).hexdigest()
    if source_sha256 != EXPECTED_SHA256:
        raise SystemExit(
            f"unexpected host libstdc++ SHA256: {source_sha256} != {EXPECTED_SHA256}"
        )

    e_phoff = struct.unpack_from("<Q", data, 32)[0]
    e_phentsize = struct.unpack_from("<H", data, 54)[0]
    e_phnum = struct.unpack_from("<H", data, 56)[0]
    found_rw_load = False
    for index in range(e_phnum):
        offset = e_phoff + index * e_phentsize
        p_type, p_flags, _p_offset, p_vaddr, _p_paddr, _p_filesz, p_memsz, _align = (
            struct.unpack_from("<IIQQQQQQ", data, offset)
        )
        if p_type == 1 and (p_flags & 2):
            if not (p_vaddr <= EH_GLOBALS_VADDR < p_vaddr + NEW_RW_MEMSZ):
                raise SystemExit("EH globals address is outside the RW LOAD segment")
            if NEW_RW_MEMSZ <= p_memsz:
                raise SystemExit("unexpected RW segment size")
            struct.pack_into("<Q", data, offset + 40, NEW_RW_MEMSZ)
            found_rw_load = True
            break
    if not found_rw_load:
        raise SystemExit("RW LOAD segment not found")

    for function_offset in (GET_GLOBALS_FAST_OFFSET, GET_GLOBALS_OFFSET):
        displacement = EH_GLOBALS_VADDR - (function_offset + 7)
        stub = b"\x48\x8d\x05" + struct.pack("<i", displacement) + b"\xc3"
        data[function_offset : function_offset + 28] = stub + b"\x90" * (28 - len(stub))

    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(data)
    return source_sha256, hashlib.sha256(data).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=STANDARD_LIBSTDCXX)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    original_sha256, patched_sha256 = patch_libstdcxx(args.source, args.output)
    print(f"source_sha256={original_sha256}")
    print(f"patched_sha256={patched_sha256}")
    print(f"output={args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
