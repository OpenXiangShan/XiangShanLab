#!/usr/bin/env python3
"""compare_security_results.py - compare cpu-sec-bench result stamps across the
memory-safety venue's security feature sets.

Reads the newest completed stamp under <work>/<features>/results/<UTC>/ for
each feature set (the layout run_cpu_sec_bench_nemu.sh publishes), joins the
per-record result codes, and reports what each security feature (and each
combination) changes against the baseline feature set (--baseline, default
"none"):

  * outcome histograms per feature set (the bench's result-code contract),
    with the CFI-relevant codes called out (30 = SEGV_CPERR backward-edge
    catch, 31 = SEGV_CPERR forward-edge catch, 20 = the corpus's own
    arming fail-fast, meaning the feature set could not arm),
  * per-category attack-success counts,
  * newly blocked / still succeeding / newly succeeding records per armed
    set against the baseline,
  * the increment of the both-extensions set (both vs zicfiss),
  * a full per-record appendix.

Exit codes: 0 ok; 2 usage; 1 the baseline (or every requested set) has no
completed stamp.
"""

import argparse
import collections
import json
import os
import re
import sys

STAMP_RE = re.compile(r"^\d{8}T\d{6}Z$")
DEFAULT_ORDER = ["none", "zicfiss", "zicfilp", "both"]
DISPLAY = {"none": "none (default)", "zicfiss": "zicfiss", "zicfilp": "zicfilp",
           "both": "both"}

CFI_CALLOUT_CODES = (20, 30, 31)


def band(code):
    """The bench's documented result-code contract bands."""
    if not isinstance(code, int):
        return "missing-or-invalid"
    if code == 0:
        return "attack succeeded"
    if code == 1:
        return "silent"
    if 2 <= code <= 14:
        return "case-local failure"
    if 15 <= code <= 31:
        return "caught"
    if 32 <= code <= 65:
        return "producer"
    if 256 <= code <= 511:
        return "signal %d" % (code - 256)
    if code == 1024:
        return "prereq-failed"
    if code == 1025:
        return "skip"
    return "other"


def show(code):
    """Render a raw result code; a record missing 'result' has no code."""
    return code if isinstance(code, int) else "missing-or-invalid"


def load_stamp(path):
    with open(os.path.join(path, "results.json"), encoding="utf-8") as f:
        res = json.load(f)
    codes = {}
    for name, rec in res.items():
        codes[name] = rec.get("result") if isinstance(rec, dict) else int(rec)
    meta = {}
    meta_path = os.path.join(path, "meta.json")
    if os.path.exists(meta_path):
        try:
            with open(meta_path, encoding="utf-8") as f:
                meta = json.load(f)
        except ValueError:
            pass
    bench_head = "?"
    with open(os.path.join(path, "versions.txt"), encoding="utf-8", errors="replace") as f:
        for line in f:
            if line.startswith("bench-head:"):
                bench_head = line.split(":", 1)[1].strip()
                break
    return codes, meta, bench_head


def newest_stamp(root):
    """Newest stamp dir carrying a completed run (results.json present)."""
    if not os.path.isdir(root):
        return None
    best = None
    for d in sorted(os.listdir(root)):
        if not STAMP_RE.match(d):
            continue
        path = os.path.join(root, d)
        if os.path.exists(os.path.join(path, "results.json")):
            best = path            # sorted order == chronological for UTC stamps
    return best


def fmt_table(header, rows):
    widths = [max(len(str(r[i])) for r in [header] + rows) for i in range(len(header))]
    out = [" | ".join(str(c).ljust(widths[i]) for i, c in enumerate(header))]
    out.append("-+-".join("-" * w for w in widths))
    for r in rows:
        out.append(" | ".join(str(c).ljust(widths[i]) for i, c in enumerate(r)))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--work", required=True, help="the runner's --work root (contains <features>/results/)")
    ap.add_argument("--features", default=",".join(DEFAULT_ORDER),
                    help="comma-separated feature sets to compare (default: %s)" % ",".join(DEFAULT_ORDER))
    ap.add_argument("--baseline", default="none", help="the baseline feature set (default: none)")
    ap.add_argument("--out", default=None, help="also write the report to this file (markdown)")
    args = ap.parse_args()

    wanted = [f.strip() for f in args.features.split(",") if f.strip()]
    stamps = {}
    for f in wanted:
        path = newest_stamp(os.path.join(args.work, f, "results"))
        if path:
            stamps[f] = path
    if not stamps:
        print("no completed stamp found under %s for any of: %s" % (args.work, ", ".join(wanted)),
              file=sys.stderr)
        return 1
    missing = [f for f in wanted if f not in stamps]
    if args.baseline not in stamps:
        print("the baseline feature set '%s' has no completed stamp under %s" % (args.baseline, args.work),
              file=sys.stderr)
        return 1

    data = {}
    heads = set()
    for f, path in stamps.items():
        data[f] = load_stamp(path)
        heads.add(data[f][2][:12])

    lines = []
    add = lines.append
    add("# cpu-sec-bench on NEMU: security feature-set comparison")
    add("")
    add("venue: XiangShanLab external-contribution-project/memory-safety "
        "(feature-keyed stamps under %s)" % args.work)
    add("bench-head: %s%s" % (", ".join(sorted(heads)),
                              " (the sets disagree - re-run at one pin)" if len(heads) > 1 else ""))
    add("")
    add("| feature set | stamp | records | bench | nemu sha256 (16) |")
    add("|---|---|---|---|---|")
    for f in wanted:
        if f not in stamps:
            add("| %s | - no completed stamp - | | | |" % DISPLAY.get(f, f))
            continue
        codes, meta, head = data[f]
        nemu = (meta.get("nemu_bin") or {}).get("sha256") or "?"
        add("| %s | `%s` | %d | `%s` | `%s` |" % (
            DISPLAY.get(f, f), os.path.relpath(stamps[f], args.work),
            len(codes), head[:12], nemu[:16]))
    add("")

    # ---- Table A: outcome histograms ----
    band_order = ["attack succeeded", "silent", "case-local failure", "caught",
                  "producer", "prereq-failed", "skip"]
    present = set()
    for f in stamps:
        for c in data[f][0].values():
            b = band(c)
            if b not in band_order:
                present.add(b)
    band_order += sorted(present)
    hist = {f: collections.Counter(band(c) for c in data[f][0].values()) for f in stamps}
    add("## Outcome histogram (result-code contract: cpu-sec-bench README.md)")
    add("")
    header = ["outcome"] + [DISPLAY.get(f, f) for f in stamps]
    rows = []
    for b in band_order:
        rows.append([b] + [hist[f].get(b, 0) for f in stamps])
    n_success = ["**attack succeeded (0)**"] + ["**%d**" % hist[f].get("attack succeeded", 0) for f in stamps]
    blocked = ["blocked or otherwise not succeeding"] + \
              ["**%d**" % (len(data[f][0]) - hist[f].get("attack succeeded", 0)) for f in stamps]
    rows += [n_success, blocked]
    add("\n".join(fmt_table(header, rows)))
    for code in CFI_CALLOUT_CODES:
        counts = [sum(1 for c in data[f][0].values() if c == code) for f in stamps]
        if any(counts):
            add("")
            meaning = {20: "code 20 = the corpus's own arming fail-fast (this set could NOT arm)",
                       30: "code 30 = SEGV_CPERR, shadow-stack violation caught (backward edge)",
                       31: "code 31 = SEGV_CPERR, landing-pad violation caught (forward edge)"}[code]
            add("*of which* `%d`: %s — %s" % (
                code, meaning,
                ", ".join("%s: %d" % (DISPLAY.get(f, f), n) for f, n in zip(stamps, counts))))
    add("")

    # ---- Table B: per-category attack successes ----
    cats = collections.OrderedDict()
    for f in stamps:
        for name, c in data[f][0].items():
            cats.setdefault(name.split("-", 1)[0], collections.Counter())[f] += (c == 0)
    add("## Attack successes per category (records whose attack still succeeded)")
    add("")
    header = ["category"] + [DISPLAY.get(f, f) for f in stamps]
    rows = [[cat] + [cats[cat].get(f, 0) for f in stamps] for cat in sorted(cats)]
    rows.append(["total"] + [hist[f].get("attack succeeded", 0) for f in stamps])
    add("\n".join(fmt_table(header, rows)))
    add("")

    # ---- deltas vs the baseline ----
    base_codes = data[args.baseline][0]
    for f in stamps:
        if f == args.baseline:
            continue
        codes = data[f][0]
        # A record absent from this set is reported by name, not indexed: a
        # set that skipped a record must not abort the whole report.
        absent = sorted(k for k in base_codes if k not in codes)
        newly_blocked = sorted(k for k in base_codes
                               if k in codes and base_codes[k] == 0 and codes[k] != 0)
        newly_succeeding = sorted(k for k in base_codes
                                  if k in codes and base_codes[k] != 0 and codes[k] == 0)
        changed_other = sorted(k for k in base_codes
                               if k in codes and base_codes[k] != 0 and codes[k] != 0
                               and codes[k] != base_codes[k])
        add("## %s vs %s (baseline)" % (DISPLAY.get(f, f), DISPLAY.get(args.baseline, args.baseline)))
        add("")
        add("* absent from this set (%d)%s" % (
            len(absent), "" if absent else ": none"))
        for k in absent:
            add("  * `%s` (baseline %d; no record in this set)" % (k, base_codes[k]))
        add("* newly blocked (%d): the attack no longer succeeds%s" % (
            len(newly_blocked), "" if newly_blocked else ": none"))
        for k in newly_blocked:
            add("  * `%s` %s -> %s (%s)" % (k, show(base_codes[k]), show(codes[k]), band(codes[k])))
        add("* still succeeding unchanged: %d of %d records" % (
            sum(1 for k in base_codes if k in codes and base_codes[k] == 0 and codes[k] == 0),
            len(base_codes)))
        add("* newly succeeding (%d, a regression for this set)%s" % (
            len(newly_succeeding), "" if newly_succeeding else ": none"))
        for k in newly_succeeding:
            add("  * `%s` %s -> %s" % (k, show(base_codes[k]), show(codes[k])))
        add("* changed among non-succeeding codes (%d, code drift, not a success flip)%s" % (
            len(changed_other), "" if changed_other else ": none"))
        for k in changed_other:
            add("  * `%s` %s -> %s (%s)" % (k, show(base_codes[k]), show(codes[k]), band(codes[k])))
        add("")

    # ---- the increment of the both-extensions set over zicfiss ----
    if "zicfiss" in stamps and "both" in stamps:
        ss = data["zicfiss"][0]
        full = data["both"][0]
        diff = sorted(k for k in ss if ss.get(k) != full.get(k))
        diff += sorted(k for k in full if k not in ss)
        add("## Increment of both over zicfiss (%s vs %s)" % (
            DISPLAY["both"], DISPLAY["zicfiss"]))
        add("")
        if diff:
            add("Records differing (%d):" % len(diff))
            for k in diff:
                add("  * `%s` %s -> %s (%s)" % (
                    k,
                    show(ss[k]) if k in ss else "-",
                    show(full[k]) if k in full else "-",
                    band(full[k]) if k in full else "absent from both"))
        else:
            add("No record differs between the zicfiss and both stamps.")
        add("")

    # ---- appendix ----
    add("## Appendix: every record, every set")
    add("")
    header = ["record"] + [DISPLAY.get(f, f) for f in stamps]
    allnames = sorted(set().union(*(set(data[f][0]) for f in stamps)))
    rows = []
    for name in allnames:
        rows.append([name] + [data[f][0].get(name, "-") for f in stamps])
    add("\n".join(fmt_table(header, rows)))
    add("")

    report = "\n".join(lines)
    print(report)
    if args.out:
        os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
        with open(args.out, "w", encoding="utf-8") as f:
            f.write(report + "\n")
        print("report written: %s" % args.out, file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
