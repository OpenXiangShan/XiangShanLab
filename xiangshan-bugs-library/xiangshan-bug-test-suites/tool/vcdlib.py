#!/usr/bin/env python3
"""Small VCD helper for the XiangShan emulator dumps.

The emulator is a Verilator build with ~1M traced signals; a full header is
~65 MB and one cycle is ~240 KB.  IDs are stable for a given emulator binary,
so build the index once (tools/vcd_index.py) and reuse it.

Usage as a library:
    from vcdlib import load_index, find, extract
    idx = load_index('index.tsv.gz')
    ids = find(idx, r'core/backend/.*/csrMod/intrMod/io_out_vstopi_IID$')
    data = extract('run.vcd', ids)
"""
import gzip, re, sys

def build_index(vcd_path):
    stack = []
    with open(vcd_path, errors='ignore') as f:
        for line in f:
            s = line.lstrip()
            if s.startswith('$scope'):
                stack.append(s.split()[2])
            elif s.startswith('$upscope'):
                stack.pop()
            elif s.startswith('$var'):
                p = s.split()
                width, vid, name = p[2], p[3], p[4]
                path = '/'.join(stack + [name])
                yield path, vid, width
            elif s.startswith('$enddefinitions'):
                break

def write_index(vcd_path, out_gz):
    with gzip.open(out_gz, 'wt') as w:
        for path, vid, width in build_index(vcd_path):
            w.write(f'{path}\t{vid}\t{width}\n')

def load_index(gz):
    d = []
    with gzip.open(gz, 'rt') as f:
        for line in f:
            p, vid, w = line.rstrip('\n').split('\t')
            d.append((p, vid, w))
    return d

def find(index, pattern, limit=None):
    rx = re.compile(pattern)
    out = [(p, i, w) for p, i, w in index if rx.search(p)]
    return out[:limit] if limit else out

def _val(tok, width):
    if tok in ('x', 'z'):
        return tok
    try:
        return int(tok, 2)
    except ValueError:
        return tok

def extract(vcd_path, ids, start=None, end=None, max_changes=None):
    """Return {id: [[time, value], ...]} for the requested ids.

    ids: iterable of VCD identifier codes (from the index).
    start/end: inclusive VCD time bounds (VCD time == emulator cycle).
    """
    idset = set(ids)
    out = {i: [] for i in idset}
    t = 0
    in_body = False
    with open(vcd_path, errors='ignore') as f:
        for line in f:
            if not in_body:
                if line.startswith('$enddefinitions'):
                    in_body = True
                continue
            c = line[0]
            if c == '#':
                t = int(line[1:])
                if end is not None and t > end:
                    break
                continue
            # value change line
            ln = line.rstrip('\n')
            if c in 'bBrR':
                parts = ln.split()
                if len(parts) != 2:
                    continue
                idt = parts[1]
                if idt in idset and (start is None or t >= start):
                    out[idt].append([t, _val(parts[0][1:], None)])
            else:
                idt = ln[1:]
                if idt in idset and (start is None or t >= start):
                    out[idt].append([t, _val(c, None)])
    return out

def last_before(changes, t):
    v = None
    for ct, cv in changes:
        if ct > t: break
        v = cv
    return v

def changes_between(changes, t0, t1):
    return [(t, v) for t, v in changes if t0 <= t <= t1]
