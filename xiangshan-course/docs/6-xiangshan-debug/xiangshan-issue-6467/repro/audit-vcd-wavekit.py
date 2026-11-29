#!/usr/bin/env python3
"""Query the clockless issue slice with wavekit; never invent a sampling clock."""
from __future__ import annotations

import argparse
from bisect import bisect_right
from pathlib import Path
import sys
from importlib.metadata import version
import hashlib
import inspect

parser = argparse.ArgumentParser()
parser.add_argument("--wavekit-root", type=Path, help="wavekit checkout containing src/wavekit")
args = parser.parse_args()
if args.wavekit_root:
    sys.path.insert(0, str(args.wavekit_root / "src"))
from wavekit import VcdReader

case = Path(__file__).resolve().parents[1]
suffixes = {
    "deq": "/physicalQueue/deqPtrExt_0_value",
    "rdata": "/physicalQueue/rdataPtrExt_0_value",
    "next": "/deqModule/io_deqPtrExtNext_0_value",
    "sqDeq": "/deqModule/io_sqDeqCnt",
    "sb0": "/deqModule/deqPtrMoveFromSbuffer_0",
    "sb1": "/deqModule/deqPtrMoveFromSbuffer_1",
    "inactive": "/deqModule/deqPtrVectorInactiveMove",
    "rmove": "/deqModule/io_rdataPtrMoveCnt",
    "empty": "/deqModule/dataQueue/io_empty",
    "cancel3": "/physicalQueue/deqCancel_3",
    "av3": "/physicalQueue/ctrlEntries_3_addrValid",
    "vi3": "/physicalQueue/ctrlEntries_3_vecInactive",
    "df": "/physicalQueue/deqPtrExt_0_first_flag",
    "ds": "/physicalQueue/deqPtrExt_0_second_flag",
    "rf": "/physicalQueue/rdataPtrExt_0_first_flag",
    "rs": "/physicalQueue/rdataPtrExt_0_second_flag",
}

with VcdReader(str(case / "evidence/sq-window-5455-5475.vcd")) as reader:
    # VcdReader exposes its vcdvcd event store. Use timestamp values from that
    # store because Reader.load_waveform requires a clock absent from this file.
    paths = list(reader.file_handle.signals)
    resolved = {}
    for key, suffix in suffixes.items():
        matches = [p for p in paths if p.endswith(suffix)]
        assert len(matches) == 1, (key, matches)
        resolved[key] = matches[0]

    def at(key, timestamp):
        tv = reader.file_handle[resolved[key]].tv
        index = bisect_right([t for t, _ in tv], timestamp) - 1
        assert index >= 0, (key, timestamp, "no known value")
        raw = tv[index][1]
        assert not any(x in raw.lower() for x in "xz"), (key, timestamp, raw)
        return int(raw, 2)

    print("reader=wavekit.VcdReader (vcdvcd timestamp event store)")
    reader_file = Path(inspect.getfile(VcdReader))
    print(f"reader_source={reader_file}")
    print(f"reader_source_sha256={hashlib.sha256(reader_file.read_bytes()).hexdigest()}")
    print(f"python={sys.version.split()[0]} numpy={version('numpy')} vcdvcd={version('vcdvcd')}")
    print(f"signals={len(paths)} begin={reader.begin_time} end={reader.end_time}")
    print("sampling=last value at/before each timestamp; timescale=1ns; clock=ABSENT")
    families = {
        "clock": ("clock", "clk"),
        "frontend/ROB/PC": ("frontend", "robidx", "_pc", "ftq"),
        "redirect/flush": ("redirect", "flush"),
        "FSM": ("state", "fsm"),
        "CSR/architectural": ("csr", "mstatus", "privilege", "difftest", "gpr", "fpr"),
        "handleFinish/uncacheMove": ("handlefinish", "uncachemove"),
    }
    for family, patterns in families.items():
        hits = [p for p in paths if any(s in p.lower() for s in patterns)]
        print(f"inventory {family}: {len(hits)} matches")
        for hit in hits:
            print(f"  {hit}")
    print("t_ns deq rdata next sqDeq sb[1:0] inactive[1:0] rmove empty inferred_uncache_popcount cancel3 df/ds rf/rs")
    for t in range(5455, 5469):
        row = {k: at(k, t) for k in suffixes}
        sb = (row["sb1"] << 1) | row["sb0"]
        residual = row["sqDeq"] - sb.bit_count() - row["inactive"].bit_count()
        assert 0 <= residual <= 2
        print(f'{t} {row["deq"]} {row["rdata"]} {row["next"]} {row["sqDeq"]} '
              f'{sb:02b} {row["inactive"]:02b} {row["rmove"]} {row["empty"]} '
              f'{residual} {row["cancel3"]} {row["df"]}/{row["ds"]} {row["rf"]}/{row["rs"]}')
        if t == 5466:
            assert (row["deq"], row["rdata"], row["next"], row["sqDeq"], sb,
                    row["inactive"], residual) == (1, 1, 3, 2, 0, 2, 1)
        if t == 5467:
            assert (row["deq"], row["rdata"], row["cancel3"], row["av3"], row["vi3"]) == (3, 1, 1, 0, 0)
    print("VCD_WITNESSES_PASS")
