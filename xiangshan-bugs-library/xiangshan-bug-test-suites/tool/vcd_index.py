#!/usr/bin/env python3
import sys, vcdlib
if __name__ == '__main__':
    vcd = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else 'index.tsv.gz'
    n = 0
    import gzip
    with gzip.open(out, 'wt') as w:
        for path, vid, width in vcdlib.build_index(vcd):
            w.write(f'{path}\t{vid}\t{width}\n'); n += 1
    print(f'{n} signals -> {out}')
