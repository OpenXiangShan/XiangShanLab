#!/usr/bin/env bash
# dtc-cfi.sh - the venue's DTC interposer for the CFI feature sets: compile the
# guest device tree with the set's extension list advertised.
#
# Why an interposer and not a template edit: workload-builder REGENERATES
# $OUT/generated-dts/<name>.dts.in on every build-firmware-linux.sh run
# (dts_generate_template in scripts/dts-config.sh), so a patch applied to the
# template never survives to the compile.  The compile itself is the venue's
# documented hook - build-firmware-linux.sh takes DTC from the environment - so
# this wrapper rewrites the .dts it is handed IN PLACE (appending the set's
# extensions to riscv,isa-extensions and to the riscv,isa string) and runs the
# real dtc on that same file.  In-place is the only ordering that satisfies
# both the compile AND workload-builder's check_dtb_memory_layout, which reads
# the SAME on-disk .dts AFTER the compile and would refuse an initramfs past
# the unpatched memory end; the template is regenerated every build, so the
# mutation carries no cross-run staleness.
#
# The rewrite is ATOMIC: the new text is written to a temporary file in the
# same directory and os.replace()d onto the original path, so a half-written
# .dts can never be observed by the compile or the layout check.  A rewrite
# failure (regex miss, no memory node, any exception) exits non-zero BEFORE
# the real dtc runs - the wrapper never execs dtc on an unpatched tree.
#
# The musl-backed sets (zicfilp and both) additionally need a LARGER memory
# node than the default 0x8000000 (128 MiB): the fully static corpus
# (~150-260 MB) would die in the initramfs load/unpack path.  STRICTLY gated
# on CFI_EXTENSIONS being exactly `zicfilp` or `zicfiss,zicfilp` (the
# interposer runs for every armed set, so an unguarded patch would repoint the
# zicfiss DT and break its memory invariance): the memory@ node's reg size is
# rewritten to NEMU_VENUE_MUSL_CFI_MEM_SIZE in place, ahead of the layout
# check above.
#
# The advertisement list is CFI_EXTENSIONS (passed on the DTC invocation line
# by venue/build-image.sh): zicfiss, zicfilp, or zicfiss,zicfilp.  The append
# order is this interposer's canonical venue order - zicfilp before zicfiss,
# regardless of the carrier's order - so the both-set DTB stays byte-stable
# with the boot-proven compiled spelling.
#
# The advertisement is a precondition of arming, not a cosmetic claim: OpenSBI
# v1.9 gates its FWFT LANDING_PAD/SHADOW_STACK advertisement on the DT hart
# features, and the kernel's user-CFI probe reads the same node.  Without it
# both firmware and kernel are blind to CFI and every armed record dies at the
# self-arm blob's fail path (exit 20).  venue/build-image.sh asserts the
# compiled DTB carries exactly the set's list, in both directions.
#
# Invoked as DTC=<this> with dtc's own argument vector; venue/build-image.sh
# installs it into $OUT with mode 0755 first (build-firmware execs "$DTC"
# directly, and this repository tracks its scripts without the executable
# bit).

set -euo pipefail

real_dtc=$(command -v dtc) || { echo "dtc-cfi: dtc not found on PATH" >&2; exit 1; }
if [ "$(readlink -f "$real_dtc")" = "$(readlink -f "$0")" ]; then
  echo "dtc-cfi: the dtc on PATH is this wrapper itself - refusing to recurse" >&2
  exit 1
fi

args=()
input=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o|-i|-d) args+=("$1" "${2:?}"); shift 2 ;;
    -*)       args+=("$1"); shift ;;
    *)
      if [ -f "$1" ]; then input=$1; fi
      args+=("$1")
      shift ;;
  esac
done
[ -n "$input" ] || { echo "dtc-cfi: no input .dts in the dtc argument list" >&2; exit 1; }

# In-place atomic rewrite of $input (the advertisement always; the memory node
# for the musl-backed sets only), then the real dtc compiles the SAME file so
# workload-builder's later read of it sees the patch.  The `|| exit 1` is
# load-bearing: it stops the wrapper before dtc on any rewrite failure.
python3 - "$input" <<'PY' || exit 1
import os, re, sys, tempfile

src = sys.argv[1]
ext_env = os.environ.get("CFI_EXTENSIONS", "")
is_musl = ext_env in ("zicfilp", "zicfiss,zicfilp")

# The advertisement is the set's list.  The canonical venue append order is
# zicfilp before zicfiss (the boot-proven compiled spelling), applied here as
# an explicit per-set table so the both list cannot drift.  The legacy
# riscv,isa string suffix is the same token list joined by underscores - the
# ISA-string spelling of the advertisement, composed from the table rather
# than spelled as a second literal so the two cannot drift apart.
ADVERT = {
    "zicfiss":         (', "zicfiss"',                     ["zicfiss"]),
    "zicfilp":         (', "zicfilp"',                     ["zicfilp"]),
    "zicfiss,zicfilp": (', "zicfilp", "zicfiss"',          ["zicfilp", "zicfiss"]),
}
if ext_env not in ADVERT:
    sys.exit("dtc-cfi: CFI_EXTENSIONS must name zicfiss/zicfilp (got %r)" % ext_env)
suffix, legacy_tokens = ADVERT[ext_env]
legacy_suffix = "".join("_" + t for t in legacy_tokens)
tokens = ext_env.split(",")

text = open(src, encoding="utf-8").read()

def add_extensions(match):
    body = match.group(1).rstrip()
    if all('"%s"' % t in body for t in tokens):
        return match.group(0)
    return 'riscv,isa-extensions = %s%s;' % (body, suffix)

def add_legacy(match):
    value = match.group(2)
    if all(t in value.split("_") for t in tokens):
        return match.group(0)
    return '%s "%s%s"' % (match.group(1), value, legacy_suffix)

text, n_ext = re.subn(r'riscv,isa-extensions\s*=\s*([^;]*);', add_extensions, text, count=1)
if n_ext != 1:
    sys.exit("dtc-cfi: the DTS carries no riscv,isa-extensions property (cannot advertise %r)" % ext_env)
# riscv,isa-base is a different property; the pattern below requires the
# assignment directly after `riscv,isa`, so it cannot match `-base`/`-extensions`.
text, n_isa = re.subn(r'(riscv,isa\s*=\s*)"([^"]*)"', add_legacy, text, count=1)
if n_isa != 1:
    sys.exit("dtc-cfi: the DTS carries no riscv,isa string (cannot advertise %r)" % ext_env)

# The musl-backed sets' raised memory node, STRICTLY gated on the two musl
# values of CFI_EXTENSIONS.  address-cells=2 size-cells=2: keep the memory@
# node's base (cells 0,1) and rewrite its size (cells 2,3) to
# NEMU_VENUE_MUSL_CFI_MEM_SIZE.
if is_musl:
    newsize = int(os.environ.get("NEMU_VENUE_MUSL_CFI_MEM_SIZE", "0"), 0)
    if newsize <= 0:
        sys.exit("dtc-cfi: the musl-backed set %r needs NEMU_VENUE_MUSL_CFI_MEM_SIZE set (got %r)"
                 % (ext_env, os.environ.get("NEMU_VENUE_MUSL_CFI_MEM_SIZE")))
    def patch_mem(match):
        node = match.group(0)
        def reg_sub(rm):
            cells = re.findall(r'0x[0-9a-fA-F]+|\d+', rm.group(1))
            if len(cells) < 4:
                return rm.group(0)
            hi = (newsize >> 32) & 0xffffffff
            lo = newsize & 0xffffffff
            return 'reg = <%s %s 0x%x 0x%x>' % (cells[0], cells[1], hi, lo)
        return re.sub(r'reg\s*=\s*<([^>]+)>', reg_sub, node, count=1)
    text, n_mem = re.subn(r'[A-Za-z0-9,_-]*memory(?:@[^{]*)?\s*\{[^}]*\};', patch_mem, text, count=1)
    if n_mem != 1:
        sys.exit("dtc-cfi: the DTS carries no memory node (cannot raise the musl-backed set's boot memory)")

# Atomic in-place write: temp file in the same directory, then os.replace.
d = os.path.dirname(os.path.abspath(src))
fd, tmp = tempfile.mkstemp(prefix=".dtc-cfi.", dir=d)
try:
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        fh.write(text)
    os.replace(tmp, src)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
PY

exec "$real_dtc" "${args[@]}"
