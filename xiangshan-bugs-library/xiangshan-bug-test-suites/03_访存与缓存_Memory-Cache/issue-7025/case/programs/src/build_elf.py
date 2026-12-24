#!/usr/bin/env python3
"""Deterministically rebuild SQ6976D01.elf and SQ6976D01.bin from SQ6976D01.s.

The original attachment SQ6976D01.elf is a compact bare-metal ELF with a
non-default layout: a single executable LOAD segment followed by three
separate read-write LOAD segments, a hand-built .shstrtab, and section
headers with sh_addralign = 0. Rebuilding it byte-identically therefore
requires both a byte-exact .s source and an explicit container layout.

Usage: build_elf.py <src.s> <out.elf> <out.bin> [--cc riscv64-unknown-elf-gcc]
"""
import argparse
import os
import struct
import subprocess
import sys
import tempfile

# Layout constants matching the original attachment.
BASE = 0x80000000
TEXT_VADDR = 0x80000000
DATA0_VADDR = 0x8003FFF8
DATA1_VADDR = 0x800400F8
DATA2_VADDR = 0x802FFC00

TEXT_SIZE = 10640
DATA_SIZE = 24
DATA2_SIZE = 2048

PHDR_OFF = 64
TEXT_OFF = 0x120
DATA0_OFF = TEXT_OFF + TEXT_SIZE
DATA1_OFF = DATA0_OFF + DATA_SIZE
DATA2_OFF = DATA1_OFF + DATA_SIZE
SHSTRTAB_OFF = DATA2_OFF + DATA2_SIZE
SHSTRTAB = b"\x00.shstrtab\x00text0\x00data0\x00data1\x00data2\x00"
SHOFF = SHSTRTAB_OFF + len(SHSTRTAB) + 1  # one zero pad byte
SHNUM = 6
SHENTSIZE = 64

EXPECTED_SECTIONS = {
    "text0": TEXT_SIZE,
    "data0": DATA_SIZE,
    "data1": DATA_SIZE,
    "data2": DATA2_SIZE,
}


def parse_sections(blob):
    shoff = struct.unpack_from("<Q", blob, 0x28)[0]
    shentsize = struct.unpack_from("<H", blob, 0x3A)[0]
    shnum = struct.unpack_from("<H", blob, 0x3C)[0]
    shstrndx = struct.unpack_from("<H", blob, 0x3E)[0]
    headers = [struct.unpack_from("<IIQQQQIIQQ", blob, shoff + i * shentsize)
               for i in range(shnum)]
    shstr = headers[shstrndx]
    names = blob[shstr[4]:shstr[4] + shstr[5]]
    sections = {}
    for header in headers[1:]:
        start = header[0]
        end = names.index(b"\x00", start)
        name = names[start:end].decode()
        sections[name] = blob[header[4]:header[4] + header[5]]
    return sections


def assemble(cc, src, obj):
    cmd = [cc, "-march=rv64gcv", "-mabi=lp64d", "-mno-relax", "-c", src, "-o", obj]
    subprocess.run(cmd, check=True)


def check_sections(sections):
    for name, size in EXPECTED_SECTIONS.items():
        if name not in sections:
            sys.exit(f"missing section {name} in assembled object")
        if len(sections[name]) != size:
            sys.exit(f"section {name} size {len(sections[name])} != expected {size}")


def build_elf(sections):
    out = bytearray()

    # ELF64 header: little-endian, OSABI GNU, ET_EXEC, EM_RISCV, e_flags 0.
    out += b"\x7fELF\x02\x01\x01\x03" + b"\x00" * 8
    out += struct.pack("<HHIQQQIHHHHHH",
                       2, 243, 1, BASE, PHDR_OFF, SHOFF, 0,
                       64, 56, 4, 64, SHNUM, 1)

    # Four PT_LOAD segments, flags R+X then R+W for each data section.
    phdrs = [
        (1, 5, TEXT_OFF, TEXT_VADDR, TEXT_VADDR, TEXT_SIZE, TEXT_SIZE, 4),
        (1, 6, DATA0_OFF, DATA0_VADDR, DATA0_VADDR, DATA_SIZE, DATA_SIZE, 4),
        (1, 6, DATA1_OFF, DATA1_VADDR, DATA1_VADDR, DATA_SIZE, DATA_SIZE, 4),
        (1, 6, DATA2_OFF, DATA2_VADDR, DATA2_VADDR, DATA2_SIZE, DATA2_SIZE, 4),
    ]
    for phdr in phdrs:
        out += struct.pack("<IIQQQQQQ", *phdr)

    assert len(out) == TEXT_OFF
    out += sections["text0"]
    out += sections["data0"]
    out += sections["data1"]
    out += sections["data2"]
    out += SHSTRTAB
    out += b"\x00"

    assert len(out) == SHOFF
    out += struct.pack("<IIQQQQIIQQ", *([0] * 10))  # section 0: SHT_NULL
    out += struct.pack("<IIQQQQIIQQ", 1, 3, 0, 0, SHSTRTAB_OFF,
                       len(SHSTRTAB), 0, 0, 1, 0)
    out += struct.pack("<IIQQQQIIQQ", 11, 1, 6, TEXT_VADDR,
                       TEXT_OFF, TEXT_SIZE, 0, 0, 0, 0)
    out += struct.pack("<IIQQQQIIQQ", 17, 1, 3, DATA0_VADDR,
                       DATA0_OFF, DATA_SIZE, 0, 0, 0, 0)
    out += struct.pack("<IIQQQQIIQQ", 23, 1, 3, DATA1_VADDR,
                       DATA1_OFF, DATA_SIZE, 0, 0, 0, 0)
    out += struct.pack("<IIQQQQIIQQ", 29, 1, 3, DATA2_VADDR,
                       DATA2_OFF, DATA2_SIZE, 0, 0, 0, 0)
    return bytes(out)


def build_bin(cc, elf_path, bin_path):
    objcopy = subprocess.check_output(
        [cc, "-print-prog-name=objcopy"], text=True).strip()
    subprocess.run([objcopy, "-O", "binary", elf_path, bin_path], check=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("src")
    parser.add_argument("out_elf")
    parser.add_argument("out_bin")
    parser.add_argument("--cc", default=os.environ.get("CC", "riscv64-unknown-elf-gcc"))
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        obj = os.path.join(tmp, "SQ6976D01.o")
        assemble(args.cc, args.src, obj)
        sections = parse_sections(open(obj, "rb").read())
        check_sections(sections)
        elf = build_elf(sections)

    os.makedirs(os.path.dirname(os.path.abspath(args.out_elf)), exist_ok=True)
    os.makedirs(os.path.dirname(os.path.abspath(args.out_bin)), exist_ok=True)
    with open(args.out_elf, "wb") as fh:
        fh.write(elf)
    build_bin(args.cc, args.out_elf, args.out_bin)


if __name__ == "__main__":
    main()
