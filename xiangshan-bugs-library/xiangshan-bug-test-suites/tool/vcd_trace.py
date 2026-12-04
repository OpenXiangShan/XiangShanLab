#!/usr/bin/env python3
"""Minimal VCD tracer for the XiangShan emulator dumps.

usage: vcd_trace.py <vcd> <prefix> <signal[,signal...]> [t0] [t1]
   <prefix> is a hierarchical name prefix that is matched literally;
   signals are matched as <prefix>.<signal> (no nested dots).
Prints change lists for each signal in the time window.
"""
import sys, re

vcd, pref, names = sys.argv[1], sys.argv[2], sys.argv[3].split(',')
t0 = int(sys.argv[4]) if len(sys.argv) > 4 else 0
t1 = int(sys.argv[5]) if len(sys.argv) > 5 else 1 << 62

want = set(names)
stack, ids, width = [], {}, {}
with open(vcd, 'r', errors='ignore') as f:
    for line in f:
        s = line.strip()
        if s.startswith('$scope'):
            stack.append(s.split()[2])
        elif s.startswith('$upscope'):
            stack.pop()
        elif s.startswith('$var'):
            parts = s.split()
            full = '.'.join(stack + [parts[4]])
            if full.startswith(pref + '.'):
                n = full[len(pref) + 1:]
                if n in want:
                    ids[parts[3]] = n
                    width[n] = parts[2]
        elif s.startswith('$enddefinitions'):
            break

seq = {k: [] for k in ids.values()}
t, state = 0, 0
with open(vcd, 'r', errors='ignore') as f:
    for line in f:
        s = line.strip()
        if s.startswith('$enddefinitions'):
            state = 1
            continue
        if not state or not s:
            continue
        if s[0] == '#':
            t = int(s[1:])
            continue
        if not (t0 <= t <= t1):
            continue
        if s.startswith('b'):
            val, code = s[1:].split()
            if code in ids:
                seq[ids[code]].append((t, val))
        elif s[0] in '01xz':
            code = s[1:]
            if code in ids:
                seq[ids[code]].append((t, s[0]))

for n in names:
    v = seq.get(n, [])
    if not v:
        print(f'--- {n}: (no transitions in window)')
        continue
    out, last = [], None
    for tt, vv in v:
        if vv != last:
            out.append((tt, vv))
            last = vv
    print(f'--- {n} (w{width.get(n)}) changes={len(out)}')
    for tt, vv in out[:30]:
        extra = ''
        try:
            extra = f'  ({int(vv,2):#x})' if len(vv) > 1 else ''
        except ValueError:
            pass
        print('   ', tt, vv, extra)
