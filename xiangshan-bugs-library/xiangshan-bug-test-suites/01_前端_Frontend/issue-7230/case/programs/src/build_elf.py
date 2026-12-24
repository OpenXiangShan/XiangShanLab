#!/usr/bin/env python3
"""Wrap assembled text0/text1/data0 sections into the exact issue ELF layout."""
import struct
import sys

EXPECTED_SIZES = {"text0": 0x1A8, "text1": 0x10, "data0": 0x3000}
SHSTRTAB = b"\x00.shstrtab\x00text0\x00text1\x00data0\x00"


def read_sections(path):
    data = open(path, "rb").read()
    if data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        raise SystemExit(f"{path}: not ELF64 little-endian")
    shoff = struct.unpack_from("<Q", data, 0x28)[0]
    shentsize, shnum, shstrndx = struct.unpack_from("<HHH", data, 0x3A)
    if shentsize != 64:
        raise SystemExit(f"{path}: unsupported section header size {shentsize}")
    headers = []
    for i in range(shnum):
        off = shoff + i * 64
        name, typ, flags, addr, offset, size, link, info, align, entsize = struct.unpack_from(
            "<IIQQQQIIQQ", data, off
        )
        headers.append((name, typ, flags, addr, offset, size))
    shstr = data[headers[shstrndx][4]:headers[shstrndx][4] + headers[shstrndx][5]]
    out = {}
    for name, typ, flags, addr, offset, size in headers:
        end = shstr.find(b"\x00", name)
        secname = shstr[name:end].decode() if name < len(shstr) else ""
        out[secname] = data[offset:offset + size]
    return out


def make_elf(sections):
    text0 = sections.get("text0")
    text1 = sections.get("text1")
    data0 = sections.get("data0")
    for name, blob in (("text0", text0), ("text1", text1), ("data0", data0)):
        if blob is None:
            raise SystemExit(f"missing section {name}")
        if len(blob) != EXPECTED_SIZES[name]:
            raise SystemExit(f"{name}: size {len(blob):#x} != {EXPECTED_SIZES[name]:#x}")

    phoff = 0x40
    text0_off = 0xE8
    text1_off = 0x290
    data0_off = 0x2A0
    shstr_off = 0x32A0
    shoff = 0x32C0

    e_ident = b"\x7fELF" + bytes([2, 1, 1, 3]) + b"\x00" * 8
    ehdr = e_ident + struct.pack(
        "<HHIQQQIHHHHHH",
        2,          # ET_EXEC
        0xF3,       # EM_RISCV
        1,          # EV_CURRENT
        0x80000000, # e_entry
        phoff,
        shoff,
        0,          # e_flags
        0x40,       # e_ehsize
        0x38,       # e_phentsize
        3,          # e_phnum
        0x40,       # e_shentsize
        5,          # e_shnum
        1,          # e_shstrndx (.shstrtab is section 1)
    )
    if len(ehdr) != 64:
        raise SystemExit("internal error: bad ELF header size")

    phdrs = b"".join([
        struct.pack("<IIQQQQQQ", 1, 5, text0_off, 0x80000000, 0x80000000, len(text0), len(text0), 4),
        struct.pack("<IIQQQQQQ", 1, 5, text1_off, 0x80300FF8, 0x80300FF8, len(text1), len(text1), 4),
        struct.pack("<IIQQQQQQ", 1, 6, data0_off, 0x80020000, 0x80020000, len(data0), len(data0), 4),
    ])

    shdrs = [
        b"\x00" * 64,
        struct.pack("<IIQQQQIIQQ", 1, 3, 0, 0, shstr_off, len(SHSTRTAB), 0, 0, 1, 0),
        struct.pack("<IIQQQQIIQQ", 0x0B, 1, 6, 0x80000000, text0_off, len(text0), 0, 0, 0, 0),
        struct.pack("<IIQQQQIIQQ", 0x11, 1, 6, 0x80300FF8, text1_off, len(text1), 0, 0, 0, 0),
        struct.pack("<IIQQQQIIQQ", 0x17, 1, 3, 0x80020000, data0_off, len(data0), 0, 0, 0, 0),
    ]

    blob = bytearray()
    blob += ehdr
    blob += phdrs
    assert len(blob) == text0_off, len(blob)
    blob += text0
    assert len(blob) == text1_off, len(blob)
    blob += text1
    assert len(blob) == data0_off, len(blob)
    blob += data0
    assert len(blob) == shstr_off, len(blob)
    blob += SHSTRTAB
    blob += b"\x00" * (shoff - len(blob))
    for sh in shdrs:
        blob += sh
    return bytes(blob)


def main():
    if len(sys.argv) != 3:
        raise SystemExit(f"usage: {sys.argv[0]} <object.o> <output.elf>")
    sections = read_sections(sys.argv[1])
    elf = make_elf(sections)
    with open(sys.argv[2], "wb") as f:
        f.write(elf)


if __name__ == "__main__":
    main()
