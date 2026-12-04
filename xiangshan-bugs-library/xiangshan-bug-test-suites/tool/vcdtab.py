#!/usr/bin/env python3
"""Dump a per-cycle table of selected signals from a (Verilator) VCD.

usage: vcdtab.py <vcd> <scope-substring> <lo> <hi> <sel1,sel2,...>

- <scope-substring> picks variables whose scope path contains that string,
  e.g. "exus_1/Vfalu" (use a unique fragment; Vfalu appears in exus_1 and
  exus_3, so pass the full axis).
- <sel1,...> are case-insensitive regexes matched against the full scope path
  plus name.  End them with "$" (e.g. "io_out_valid$") to avoid matching
  submodule nets whose leaf name merely contains the same text
  ("^" anchors match the whole path's start, not the leaf).
- one output line per VCD timestamp in [#lo, #hi]; each cell is label=value.
  "?" means the signal has not changed yet inside the dumped window.

Verilator VCDs from build/emu-<SHA> use flat names and #N == simulator cycle.
"""
import re
import sys

path, target = sys.argv[1], sys.argv[2]
lo, hi = int(sys.argv[3]), int(sys.argv[4])
sels = sys.argv[5].split(',')   # each is a regex, matched within the target subtree

stack = []
codes = {}


def in_target():
    p = '/'.join(stack)
    i = p.find(target)
    return i >= 0 and (i + len(target) == len(p) or p[i + len(target)] == '/')


for line in open(path, errors='replace'):
    s = line.strip()
    if s.startswith('$scope'):
        m = re.match(r'\$scope (\w+) (\S+) \$end', s)
        stack.append(m.group(2))
    elif s.startswith('$upscope'):
        if stack:
            stack.pop()
    elif s.startswith('$var') and in_target():
        m = re.match(r'\$var (\w+) (\d+) (\S+) (\S+)', s)
        if m:
            codes.setdefault(m.group(3), set()).add('/'.join(stack) + '.' + m.group(4))

picked = []  # list of (code, label)
for k in sels:
    rex = re.compile(k, re.I)
    hits = []
    for i, names in codes.items():
        for n in names:
            if rex.search(n):
                hits.append((n, i))
    hits.sort()
    for n, i in hits:
        if (i, k) not in picked:
            picked.append(((i, k), n.split(target)[-1].lstrip('/').replace('io_', 'i_')))

pat = re.compile(r'^(?:([01xzb])(\S+)|([bB])([01xz]+)\s+(\S+))$')
last = {}


def emit(t):
    print('#' + str(t) + ' ' + ' '.join(f'{lab}={last.get(key, "?")}' for key, lab in picked))


for line in open(path, errors='replace'):
    s = line.rstrip('\n')
    if s.startswith('#'):
        nt = int(s[1:])
        if lo <= nt <= hi:
            emit(nt)
        continue
    mm = pat.match(s.strip())
    if not mm:
        continue
    v, i = (mm.group(1), mm.group(2)) if mm.group(1) else (mm.group(4), mm.group(5))
    for key, lab in picked:
        if key[0] == i:
            last[key] = v
