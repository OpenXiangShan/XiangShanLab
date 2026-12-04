#!/usr/bin/env python3
"""List VCD signals whose hierarchical name starts with a prefix and whose
leaf name matches a regex.

usage: tools/vcd_find.py <vcd> <prefix> <regex> [max]
"""
import re
import sys


def main():
    vcd, prefix, pat = sys.argv[1], sys.argv[2], sys.argv[3]
    maxn = int(sys.argv[4]) if len(sys.argv) > 4 else 200
    rx = re.compile(pat)
    scopes, n = [], 0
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
                if full.startswith(prefix + ".") and rx.search(p[4]):
                    print(f"{p[2]:>4s} {full}")
                    n += 1
                    if n >= maxn:
                        print(f"... (stopped at {maxn})")
                        return


if __name__ == "__main__":
    main()
