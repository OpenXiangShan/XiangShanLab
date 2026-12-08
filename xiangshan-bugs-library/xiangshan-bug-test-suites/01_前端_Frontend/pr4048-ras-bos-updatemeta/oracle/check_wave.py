#!/usr/bin/env python3
"""pr4048 wave oracle.

PR #4048: RAS's `update.meta` was only latched when the committed update was a
call/ret (`RegEnable(..., io.update.valid && (is_call || is_ret))`), so the
commit-side `commit_meta_TOSW/ssp` kept a stale value for every other committed
instruction.  The fix latches on every valid update.

Observable differential (internal, no architectural effect):
  at a committed update that is NOT a call/ret, `RASStack.commit_meta_*` must
  advance from the previous cycle's value only in the fixed build.

usage: check_wave.py --bug <bug.vcd> --fix <fix.vcd> [--json]
exit 0 iff the pair shows the bug signature (bug=0 advances, fix>=1).
"""
import argparse
import json
import sys

RAS = "TOP.SimTop.l_soc.core_with_l2.core.frontend.inner_bpu.predictors.ras"
STACK = RAS + ".RASStack"
PRED = "TOP.SimTop.l_soc.core_with_l2.core.frontend.inner_bpu.predictors"

WANT = {
    RAS: ["updateValid", "update_r_ftb_entry_isCall", "update_r_ftb_entry_isRet"],
    STACK: ["io_commit_meta_ssp", "io_commit_meta_TOSW_value"],
    PRED: ["io_update_bits_pc"],
}


def read_vcd(path):
    """Return {full_name: [(time, value_string), ...]} for WANT signals."""
    wanted = {(scope, leaf): f"{scope}.{leaf}" for scope, leaves in WANT.items() for leaf in leaves}
    stack, ids, widths = [], {}, {}
    with open(path, errors="ignore") as f:
        for line in f:
            s = line.strip()
            if s.startswith("$scope"):
                stack.append(s.split()[2])
            elif s.startswith("$upscope"):
                stack.pop()
            elif s.startswith("$var"):
                p = s.split()
                full = ".".join(stack + [p[4]])
                for sc, leaves in WANT.items():
                    if full.startswith(sc + "."):
                        leaf = full[len(sc) + 1:]
                        if "." not in leaf and leaf in leaves:
                            ids[p[3]] = full
                            widths[full] = int(p[2])
            elif s.startswith("$enddefinitions"):
                break

    seq = {full: [] for full in ids.values()}
    t = 0
    started = False
    with open(path, errors="ignore") as f:
        for line in f:
            s = line.strip()
            if not started:
                if s.startswith("$enddefinitions"):
                    started = True
                continue
            if not s:
                continue
            if s[0] == "#":
                t = int(s[1:])
            elif s.startswith("b"):
                val, code = s[1:].split()
                if code in ids:
                    try:
                        out = int(val, 2)
                    except ValueError:
                        out = val          # x/z: keep raw, still comparable
                    seq[ids[code]].append((t, out))
            elif s[0] in "01xz":
                code = s[1:]
                if code in ids:
                    seq[ids[code]].append((t, s[0]))
    for full in seq:
        if widths.get(full) and widths[full] > 1:
            seq[full] = [(tt, vv if isinstance(vv, str) else vv) for tt, vv in seq[full]]
    return seq, widths


def at(seq, t):
    """Value of a signal at time t (carry forward); None if no earlier change."""
    val = None
    for tt, vv in seq:
        if tt > t:
            break
        val = vv
    return val


def analyse(path):
    seq, widths = read_vcd(path)

    def s(scope, leaf):
        return seq.get(f"{scope}.{leaf}", [])

    upd = s(RAS, "updateValid")
    is_call = s(RAS, "update_r_ftb_entry_isCall")
    is_ret = s(RAS, "update_r_ftb_entry_isRet")
    ssp = s(STACK, "io_commit_meta_ssp")
    tosw = s(STACK, "io_commit_meta_TOSW_value")
    pc = s(PRED, "io_update_bits_pc")

    missing = [n for n, v in (("updateValid", upd), ("isCall", is_call),
                              ("isRet", is_ret), ("commit_meta_ssp", ssp),
                              ("commit_meta_TOSW", tosw), ("update_pc", pc))
               if not v]
    # every rising edge of updateValid is one committed BPU update
    valid_times = [t for (t, v) in upd if v in (1, "1")]
    events, callret_events = [], []
    for t in valid_times:
        c, r = at(is_call, t), at(is_ret, t)
        if c is None or r is None:
            continue
        cur = (at(ssp, t), at(tosw, t))
        prev = (at(ssp, t - 1), at(tosw, t - 1))
        if None in cur or None in prev:
            continue
        if cur == prev:
            continue
        pcv = at(pc, t)
        item = (t, cur[0], cur[1], pcv)
        if c in (1, "1") or r in (1, "1"):
            callret_events.append(item)
        else:
            events.append(item)
    return {
        "file": path,
        "missing": missing,
        "updates": len(valid_times),
        "non_callret_advances": events,
        "callret_advances": callret_events,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bug", required=True)
    ap.add_argument("--fix", required=True)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    bug = analyse(args.bug)
    fix = analyse(args.fix)

    inconclusive = bool(bug["missing"] or fix["missing"])
    # Bug signature: stale meta on non-call/ret commits in the bug build, and
    # the same commits correctly advance meta in the fixed build.
    reproduced = (
        not inconclusive
        and len(bug["non_callret_advances"]) == 0
        and len(fix["non_callret_advances"]) >= 1
        and len(fix["callret_advances"]) >= 1
        and bug["updates"] > 0
        and fix["updates"] > 0
    )
    result = "INCONCLUSIVE" if inconclusive else ("BUG" if reproduced else "PASS")
    out = {"bug": bug, "fix": fix, "reproduced": reproduced, "result": result}
    if args.json:
        print(json.dumps(out, indent=2, ensure_ascii=False))
    else:
        for name, r in (("bug", bug), ("fix", fix)):
            print(f"{name}: updates={r['updates']} "
                  f"non_callret_advances={len(r['non_callret_advances'])} "
                  f"callret_advances={len(r['callret_advances'])}")
            if r["missing"]:
                print(f"  missing signals: {', '.join(r['missing'])}")
            for t, sspv, tow, pcv in r["non_callret_advances"]:
                pcs = f"0x{pcv:x}" if isinstance(pcv, int) else "?"
                ssps = f"0x{sspv:x}" if isinstance(sspv, int) else str(sspv)
                tows = f"0x{tow:x}" if isinstance(tow, int) else str(tow)
                print(f"  @{t}: pc={pcs} commit_meta_ssp={ssps} TOSW={tows}")
        print(f"RESULT pr4048 {result}")
    return 0 if reproduced else 1


if __name__ == "__main__":
    sys.exit(main())
