#!/usr/bin/env bash
set -euo pipefail
# assert-class-identity.sh MODE TEST_DIR MANIFEST OBJDUMP READELF
#
# Asserts ONE CFI condition class's corpus IDENTITY on the staged binaries - the
# facts no staged or guest sys_info records (no compile flags are recorded).
# MODE (argv[1]) names the class; a missing or unknown mode is a die(2) with
# the usage line - no default branch, no silent fall-through, so a mis-wired
# call site dies at deploy instead of silently running another class's
# assertions.
#
#   --expect-musl-lp    the zicfilp LP class: a fully static musl-CFI corpus
#                       (no PT_INTERP, no NEEDED), every unit tagged zicfilp,
#                       every cfi-* unit a pure-LP census (lpad > 0,
#                       sspush == 0, sspopchk == 0).
#   --expect-musl-both  the both musl both-edges class: the same fully static
#                       corpus, every unit tagged BOTH zicfilp and zicfiss, and
#                       an AGGREGATED census over the cfi-* set (>= 1 unit with
#                       lpad > 0, >= 1 with sspush > 0, >= 1 with sspopchk > 0).
#                       The aggregate form is deliberate: a per-unit
#                       requirement for any signature would be an
#                       unsatisfiable gate if a unit is leaf-only or
#                       label-free.  Each cfi-* unit's profile is printed so a
#                       successor can tighten to the LP mode's per-unit form.
#   --expect-glibc      the zicfiss armed glibc class: DYNAMIC over the
#                       manifest's `units` (support files excluded - a support
#                       file may legitimately link static): PT_INTERP present
#                       and naming ld-linux (never ld-musl), NEEDED entries
#                       present, zero musl markers - plus the positive class
#                       evidence: the zicfiss ISA tag per unit and an AGGREGATED
#                       sspush > 0 / sspopchk > 0 census over the cfi-* set (a
#                       GCC-16 glibc corpus built without the class flags must
#                       fail here).
#
# Ported from cpu-sec-test-env scripts/riscv64/assert_class_identity.sh
# (2026-12-10 state); the manifest shape is venue/corpus-manifest.py's, which
# is that script's consumer's own shape.  The unit set is ENUMERATED FROM THE
# MANIFEST (its `units` entries plus, for the musl modes, the
# `support_files` - never a directory scan), with the image builder's
# side-file exemption for the non-ELF registry side files (a magic-byte test
# first); a zero-unit enumeration is a FAIL, and the unit count is
# cross-checked against the manifest's own `units` count.
#
# PASS/FAIL evidence lines go to stdout; exit non-zero on any FAIL.  Every PASS
# and FAIL line carries the `venue/assert-class-identity` literal.  Evidence
# hygiene (the corpus is adversarial by the repository's trust boundary): every
# interpolated value the corpus authored - the interpreter path, the ISA tag, a
# NEEDED name - passes through san(), which strips control characters, so no
# gate line can be forged or spliced from corpus content; the arch-token loop
# reads its tokens via mapfile into an array (no unquoted command substitution
# in a for-list).

die() { echo "venue/assert-class-identity: $*" >&2; exit 2; }

USAGE="usage: $0 --expect-musl-lp|--expect-musl-both|--expect-glibc TEST_DIR MANIFEST OBJDUMP READELF"
if [ $# -ne 5 ]; then
  echo "$USAGE" >&2
  exit 2
fi
MODE=$1
case "$MODE" in
  --expect-musl-lp|--expect-musl-both|--expect-glibc) ;;
  *) echo "$USAGE" >&2; exit 2 ;;
esac
TEST_DIR=$2
MANIFEST=$3
OBJDUMP=$4
READELF=$5

[ -d "$TEST_DIR" ] || die "TEST_DIR '$TEST_DIR' is not a directory"
[ -f "$MANIFEST" ] || die "MANIFEST '$MANIFEST' is not a file"
[ -x "$OBJDUMP" ] || die "OBJDUMP '$OBJDUMP' is not executable"
[ -x "$READELF" ] || die "READELF '$READELF' is not executable"

fails=0
pass() { echo "PASS  venue/assert-class-identity: $*"; }
fail() { echo "FAIL  venue/assert-class-identity: $*"; fails=$((fails + 1)); }
san() {  # strip control characters from corpus-authored text before an evidence line
  local s=${1:-}
  s=${s//[[:cntrl:]]/?}
  printf '%s' "$s"
}

# ---- enumerate the unit set from the manifest (never a directory scan) ----
mapfile -t rows < <(python3 - "$MANIFEST" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
print("TOOLCHAIN\t" + (m.get("toolchain") or ""))
print("UNITCOUNT\t%d" % len(m.get("units", [])))
for u in m.get("units", []):
    print("UNIT\t" + u["name"])
for s in m.get("support_files", []):
    print("SUPPORT\t" + s["name"])
for s in m.get("side_files", []):
    print("SIDE\t" + s["name"])
PY
)
TOOLCHAIN=""
UNITCOUNT=0
ENUM_UNITS=0
UNITS=()
SUPPORT=()
SIDE_BASES=()
for row in "${rows[@]}"; do
  kind=${row%%$'\t'*}
  val=${row#*$'\t'}
  case "$kind" in
    TOOLCHAIN) TOOLCHAIN=$val ;;
    UNITCOUNT) UNITCOUNT=$val ;;
    UNIT)      UNITS+=("$val"); ENUM_UNITS=$((ENUM_UNITS + 1)) ;;
    SUPPORT)   SUPPORT+=("$val") ;;
    SIDE)      SIDE_BASES+=("$(basename "$val")") ;;
  esac
done

# ---- (i) the manifest toolchain is the GCC 16 pin (every class) ----
case "$TOOLCHAIN" in
  *riscv64-unknown-linux-gnu*) pass "manifest toolchain is the GCC 16 pin: $(san "$TOOLCHAIN")" ;;
  *) fail "manifest toolchain '$(san "$TOOLCHAIN")' does not name riscv64-unknown-linux-gnu (the GCC 16 pin)" ;;
esac

# ---- no vacuous quantifier: the enumerated unit set must be non-empty and
#      match the manifest's own declared unit count ----
if [ "$UNITCOUNT" -ge 1 ] && [ "$ENUM_UNITS" -eq "$UNITCOUNT" ] && [ "${#UNITS[@]}" -gt 0 ]; then
  pass "enumerated $ENUM_UNITS unit(s) from the manifest (declared $UNITCOUNT) plus ${#SUPPORT[@]} support file(s)"
else
  fail "the manifest enumerated no usable unit set (units=$ENUM_UNITS, declared=$UNITCOUNT, files=${#UNITS[@]}) - refusing a vacuous quantifier"
fi

is_side_base() { local b=$1 s
  for s in ${SIDE_BASES[@]+"${SIDE_BASES[@]}"}; do [ "$b" = "$s" ] && return 0; done
  return 1
}
ext_name() { printf '%s\n' "$1" | sed -E 's/[0-9]+(p[0-9]+)?$//'; }
# tag_has TAG WANT: the ISA-extension token set carries WANT (version suffixes
# stripped).  mapfile, not an unquoted command substitution in a for-list.
tag_has() { # tag want
  local t
  local -a toks=()
  mapfile -t toks < <(printf '%s\n' "${1#rv64}" | tr '_' '\n')
  for t in "${toks[@]}"; do
    [ "$(ext_name "$t")" = "$2" ] && return 0
  done
  return 1
}

# The checked set per mode: the glibc mode pins its dynamic checks to the corpus
# units (a support file may legitimately link static); the musl modes cover the
# support files too (the acc-check-ASLR support ELF is class-built and static).
CHECKED=("${UNITS[@]}")
if [ "$MODE" != --expect-glibc ]; then CHECKED+=("${SUPPORT[@]}"); fi
WANT_TAGS=(zicfilp)
if [ "$MODE" = --expect-musl-both ]; then WANT_TAGS=(zicfilp zicfiss); fi

censused_cfi=0
agg_lpad=0
agg_ss=0
agg_sp=0
for name in ${CHECKED[@]+"${CHECKED[@]}"}; do
  rel=${name#test/}
  path="$TEST_DIR/$rel"
  base=$(basename "$rel")
  # The manifest's names are not env-side authored: every evidence emission
  # below uses the sanitized forms, so a hostile manifest field cannot forge or
  # splice a gate line.
  safe_name=$(san "$name")
  if [ ! -f "$path" ]; then
    fail "$safe_name: staged unit absent at $(san "$path")"
    continue
  fi
  # magic-byte test first: a non-ELF must be a declared side file, else a defect
  if [ "$(head -c 4 "$path")" != $'\x7fELF' ]; then
    if is_side_base "$base"; then
      continue
    fi
    fail "$safe_name: not an ELF and not a declared side file"
    continue
  fi
  interp=$("$READELF" -lW "$path" | sed -n 's/.*Requesting program interpreter: \([^]]*\).*/\1/p')
  needed=$("$READELF" -d "$path" | grep -c 'NEEDED' || true)
  tag=$("$READELF" -A "$path" | sed -n 's/.*Tag_RISCV_arch: *"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p')

  if [ "$MODE" = --expect-glibc ]; then
    # (a) dynamic glibc link: PT_INTERP naming ld-linux, NEEDED present, no
    #     musl marker in either the interpreter or the NEEDED names
    case "$interp" in
      "")        fail "$safe_name: carries no PT_INTERP - not a dynamic glibc-class unit" ;;
      *ld-linux*) pass "$safe_name: PT_INTERP is the glibc loader: $(san "$interp")" ;;
      *)         fail "$safe_name: PT_INTERP '$(san "$interp")' does not name ld-linux (the armed glibc class)" ;;
    esac
    case "$interp" in
      *musl*) fail "$safe_name: PT_INTERP '$(san "$interp")' names musl - a musl marker in the glibc class" ;;
    esac
    if [ "${needed:-0}" -gt 0 ]; then
      pass "$safe_name: carries $needed NEEDED entries (dynamic glibc link)"
    else
      fail "$safe_name: carries no NEEDED entry - a glibc-class unit must link the dynamic runtime"
    fi
    musl_needed=$("$READELF" -d "$path" | grep -c 'NEEDED.*musl' || true)
    if [ "${musl_needed:-0}" -ne 0 ]; then
      fail "$safe_name: $musl_needed NEEDED entr(y/ies) name musl - a musl marker in the glibc class"
    fi
    # (b) positive class evidence: the zicfiss ISA tag
    if tag_has "$tag" zicfiss; then
      pass "$safe_name: Tag_RISCV_arch carries zicfiss"
    else
      fail "$safe_name: Tag_RISCV_arch '$(san "$tag")' carries no zicfiss token"
    fi
  else
    # musl: fully static (no PT_INTERP, no NEEDED) and the class's ISA tags
    if [ -n "$interp" ]; then
      fail "$safe_name: carries PT_INTERP '$(san "$interp")' - not fully static"
    fi
    if [ "${needed:-0}" -ne 0 ]; then
      fail "$safe_name: carries $needed NEEDED entries - not fully static"
    fi
    if [ -z "$interp" ] && [ "${needed:-0}" -eq 0 ]; then
      pass "$safe_name: fully static (no PT_INTERP, no NEEDED)"
    fi
    for want in ${WANT_TAGS[@]+"${WANT_TAGS[@]}"}; do
      if tag_has "$tag" "$want"; then
        pass "$safe_name: Tag_RISCV_arch carries $want"
      else
        fail "$safe_name: Tag_RISCV_arch '$(san "$tag")' carries no $want token"
      fi
    done
  fi

  # the cfi-* census (every mode)
  case "$base" in
    cfi-*)
      lp=$("$OBJDUMP" -d "$path" | grep -c '\blpad\b' || true)
      ss=$("$OBJDUMP" -d "$path" | grep -c '\bsspush\b' || true)
      sp=$("$OBJDUMP" -d "$path" | grep -c '\bsspopchk\b' || true)
      censused_cfi=$((censused_cfi + 1))
      agg_lpad=$((agg_lpad + lp))
      agg_ss=$((agg_ss + ss))
      agg_sp=$((agg_sp + sp))
      if [ "$MODE" = --expect-musl-lp ]; then
        if [ "${lp:-0}" -gt 0 ] && [ "${ss:-0}" -eq 0 ] && [ "${sp:-0}" -eq 0 ]; then
          pass "$safe_name: pure-LP census (lpad=$lp sspush=$ss sspopchk=$sp)"
        else
          fail "$safe_name: not pure-LP (lpad=${lp:-0} sspush=${ss:-0} sspopchk=${sp:-0}; lpad>0 and sspush=sspopchk=0 required)"
        fi
      else
        echo "venue/assert-class-identity:   profile $safe_name (lpad=$lp sspush=$ss sspopchk=$sp)"
      fi
      ;;
  esac
done

# ---- the per-mode census verdict ----
case "$MODE" in
  --expect-musl-lp)
    if [ "$censused_cfi" -ge 1 ]; then
      pass "censused $censused_cfi cfi-* unit(s) for the pure-LP signature"
    else
      fail "no cfi-* unit to census - the LP class's forward-edge signature is unproven"
    fi
    ;;
  --expect-musl-both)
    if [ "$censused_cfi" -ge 1 ] && [ "$agg_lpad" -gt 0 ] && [ "$agg_ss" -gt 0 ] && [ "$agg_sp" -gt 0 ]; then
      pass "aggregated census over $censused_cfi cfi-* unit(s): lpad>0, sspush>0, sspopchk>0"
    else
      fail "aggregated census over $censused_cfi cfi-* unit(s) misses a signature (lpad=$agg_lpad sspush=$agg_ss sspopchk=$agg_sp; each >0 required)"
    fi
    ;;
  --expect-glibc)
    if [ "$censused_cfi" -ge 1 ] && [ "$agg_ss" -gt 0 ] && [ "$agg_sp" -gt 0 ]; then
      pass "aggregated shadow-stack census over $censused_cfi cfi-* unit(s): sspush>0, sspopchk>0"
    else
      fail "aggregated shadow-stack census over $censused_cfi cfi-* unit(s) misses a signature (sspush=$agg_ss sspopchk=$agg_sp; each >0 required)"
    fi
    ;;
esac

if [ "$fails" -ne 0 ]; then
  echo "venue/assert-class-identity: FAIL ($MODE) - $fails finding(s) over ${#CHECKED[@]} class file(s)"
  exit 1
fi
echo "venue/assert-class-identity: ok ($MODE) - ${#CHECKED[@]} class file(s) match the class identity"
