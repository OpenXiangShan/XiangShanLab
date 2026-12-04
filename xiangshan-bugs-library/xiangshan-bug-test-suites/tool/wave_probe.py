#!/usr/bin/env python3
"""Dump selected VCD signal transitions from a XiangShan emulator waveform.

usage:
    wave_probe.py <vcd> [--index index.tsv.gz] [--from T0] [--to T1]
                  [--max N] <pattern> [<pattern> ...]

Each <pattern> is a regular expression matched against the full Verilator
signal path (see tools/vcd_index.py / wave/index.tsv.gz).  For every pattern
the matching signals and their value changes are printed as

    <short name>
        t=<cycle> <value>
        ...

Values are printed in hex when the signal is wider than 1 bit and in
decimal otherwise.  Time bounds are VCD times, which equal emulator cycles.
"""
import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vcdlib import load_index, find, extract  # noqa: E402


def short(path):
    parts = path.split('/')
    for i, p in enumerate(parts):
        if p in ('csrMod', 'intrMod', 'ctrlBlock'):
            return '/'.join(parts[i:])
    return '/'.join(parts[-4:])


def fmt(value, width):
    if isinstance(value, str):
        return value
    if width and int(width) > 1:
        return '0x%x' % value
    return str(value)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('vcd')
    ap.add_argument('--index', default=os.path.join(
        os.path.dirname(os.path.abspath(__file__)), '..', 'wave', 'index.tsv.gz'))
    ap.add_argument('--from', dest='t0', type=int, default=None)
    ap.add_argument('--to', dest='t1', type=int, default=None)
    ap.add_argument('--max', type=int, default=400)
    ap.add_argument('patterns', nargs='+')
    a = ap.parse_args()

    index = load_index(a.index)
    groups = []
    all_ids = []
    for pat in a.patterns:
        hits = find(index, pat)
        if not hits:
            print(f'!! no signal matches {pat!r}')
            continue
        groups.append((pat, hits))
        all_ids.extend(h[1] for h in hits)

    data = extract(a.vcd, all_ids, start=a.t0, end=a.t1)
    for pat, hits in groups:
        names = [h[0] for h in hits]
        print(f'== {pat}')
        for path, vid, width in hits:
            ch = data.get(vid, [])
            ch = [(t, v) for t, v in ch if (a.t0 is None or t >= a.t0)
                  and (a.t1 is None or t <= a.t1)]
            if len(ch) > a.max:
                head, tail = ch[:a.max // 2], ch[-a.max // 2:]
                body = head + [('...', '...')] + tail
            else:
                body = ch
            print(f'  {short(path)} [{width}b] changes={len(ch)}')
            for t, v in body:
                if t == '...':
                    print('        ...')
                else:
                    print(f'        t={t} {fmt(v, width)}')
        del names
    return 0


if __name__ == '__main__':
    sys.exit(main())
