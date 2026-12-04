#!/usr/bin/env python3
"""Decode the UART byte stream from an emulator VCD.

usage: tools/wave_uart.py <vcd> [t0] [t1]
The character is sampled at each rising edge of difftest_uart_out_valid.
"""
import sys


def main():
    vcd = sys.argv[1]
    t0 = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    t1 = int(sys.argv[3]) if len(sys.argv) > 3 else 1 << 62
    want = {
        "TOP.SimTop.difftest_uart_out_valid": "v",
        "TOP.SimTop.difftest_uart_out_ch": "ch",
    }
    scopes, ids = [], {}
    with open(vcd, errors="ignore") as f:
        for line in f:
            s = line.strip()
            if s.startswith("$enddefinitions"):
                break
            if s.startswith("$scope"):
                scopes.append(s.split()[2])
            elif s.startswith("$upscope"):
                scopes.pop()
            elif s.startswith("$var"):
                p = s.split()
                full = ".".join(scopes + [p[4]])
                if full in want:
                    ids[p[3]] = want[full]
    seq = {v: [] for v in want.values()}
    t, started = 0, False
    with open(vcd, errors="ignore") as f:
        for line in f:
            s = line.strip()
            if s.startswith("$enddefinitions"):
                started = True
                continue
            if not started or not s:
                continue
            if s[0] == "#":
                t = int(s[1:])
                continue
            if t < t0 or t > t1:
                continue
            if s[0] == "b":
                val, code = s[1:].split()
                if code in ids:
                    seq[ids[code]].append((t, int(val, 2)))
            elif s[0] in "01xz":
                code = s[1:]
                if code in ids:
                    seq[ids[code]].append((t, {"1": 1, "0": 0}.get(s[0], s[0])))

    def val_at(series, when):
        cur = None
        for tt, x in series:
            if tt > when:
                break
            cur = x
        return cur

    out, prev = [], 0
    for tt, x in seq["v"]:
        if x == 1 and prev == 0:
            out.append(chr(val_at(seq["ch"], tt)))
        prev = x
    sys.stdout.write("".join(out))


if __name__ == "__main__":
    main()
