# pins.sh - the single source of truth for the NEMU venue's upstream pins.
#
# Sourced by run_cpu_sec_bench_nemu.sh and every script under venue/.  POSIX
# sh only: no bashisms, no side effects.  One pin per input, nowhere else.
#
# Provenance: the values are carried from the cpu-sec-test-env riscv64-nemu
# lane family's env.sh at the four-condition state (verified there 2026-12-10,
# stamps 20261210T065457Z none / 20261210T060056Z zicfiss /
# 20261210T071410Z zicfilp / 20261210T070440Z both).  They name upstream
# projects, not the env repo; this venue is independent of it.
#
# NOT pinned here: the cpu-sec-bench checkout and the NEMU interpreters.  Both
# are the user's own clones at arbitrary locations (the driver takes their
# paths); the run records the bench HEAD/tree and the interpreter sha256 per
# stamp instead of pinning them.
#
# NEMU: ONE upstream repository serves every feature set - user-mode CFI
# (Zicfilp/Zicfiss) merged upstream with PR #1211 (2026-12-08), and the
# riscv64-xs-cfi_defconfig ships in that same tree (three lines apart from
# riscv64-xs_defconfig).  The plain and armed sets each build one interpreter
# from their own defconfig; NEMU_COMMIT and NEMU_CFI_COMMIT are the same
# commit because the source tree is the same.

# ---- guest image upstream inputs (fetched once into $WORK/src, reused) ----
# workload-builder: the assembler scripts (gcpt/OpenSBI/firmware packing) and
# the NEMU guest-kernel fragment the image build reads.
WB_COMMIT=b7c321dec6ad6f4c78abcaefc722b59b4043503c
WB_URL=https://github.com/OpenXiangShan/workload-builder
# OpenSBI fw_jump bootloader, built with workload-builder's config and patch.
# v1.9: the OpenSBI that advertises the SBI FWFT LANDING_PAD + SHADOW_STACK
# features user-mode CFI needs; QEMU's bundled firmware does not.
OPENSBI_COMMIT=cbf9f6734dd85a982c63e3cb5db7ffe09da839ca
OPENSBI_URL=https://github.com/riscv-software-src/opensbi
# LibCheckpointAlpha - the gcpt startup payload the image carries at DRAM base.
LCA_COMMIT=5169da768d18f4682a489eaabe7c071df6d6ef88
LCA_URL=https://github.com/openxiangshan/LibCheckpointAlpha

# Guest kernel.  The 7.3 LTS line is the first with CONFIG_RISCV_USER_CFI
# (user-mode CFI has no kernel symbol at all before 7.0): the armed feature
# sets' shadow-stack arming needs it, and one lane-agnostic kernel serves every
# feature set - arming is gated on the PLATFORM's ISA advertisement (the guest
# DT decides), so the default (no-advertisement) boot behaves exactly like a
# non-CFI kernel.  The 6.x vector rationale still holds and is why the vector
# pair is forced in the config: the cross glibc is RVA23U64 machine code whose
# memcpy executes vector instructions, so the kernel must support userspace
# vector (Linux 6.5+) and default it on.
KERNEL_VERSION=7.3.8
KERNEL_URL=https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.8.tar.xz
KERNEL_SHA256=92e118f37ec9971bb20f91144cc5907fac4af7899f60109681ce2462e0e22eec

# ---- the NEMU upstream (one tree, two defconfigs) ----
# Both interpreters this venue runs come from this one commit: the plain
# interpreter is the riscv64-xs_defconfig build, the CFI interpreter the
# riscv64-xs-cfi_defconfig build (CONFIG_RV_CFI=y, the ssp CSR).  The driver
# still takes the built binaries as paths (they are the user's own clones);
# these commits are the record of WHICH upstream they must be, and the run
# stamps the per-binary sha256 and the checkout HEAD.
NEMU_COMMIT=bec5a55198fbca79b3b2dec011dd19ee9d95240d
NEMU_CFI_COMMIT=bec5a55198fbca79b3b2dec011dd19ee9d95240d

# musl 1.2.6 - the musl-CFI staging's libc input (the zicfilp LP class and the
# both musl both-edges class link it; see venue/stage-musl-cfi.sh).  The
# tarball is seeded from MUSL_TARBALL or CPU_SEC_BENCH_SEED_DIR; sha256 is
# verified before use.
MUSL_VERSION=1.2.6
MUSL_URL=https://musl.libc.org/releases/musl-1.2.6.tar.gz
MUSL_SHA256=d585fd3b613c66151fc3249e8ed44f77020cb5e6c1e635a616d3f9f82460512a
# The standalone musl-CFI staging build's bound (seconds; measured ~10 min
# cold).  Kept below DEPLOY_TIMEOUT so the inner bound fires first.
MUSL_CFI_BUILD_TIMEOUT=1800

# The musl-backed conditions' device-tree memory node (bytes): the fully
# static corpus (~150-260 MB) does not fit the default 128 MiB node.  Written
# into the guest DT by the venue interposer (venue/dtc-cfi.sh) and asserted by
# venue/build-image.sh.  The interposer is a grandchild process, so this pin
# reaches it on the DTC invocation line as an explicit VAR= assignment.
NEMU_VENUE_MUSL_CFI_MEM_SIZE=0x40000000

# Static guest userspace.
BUSYBOX_VERSION=1.36.1
BUSYBOX_URL=https://busybox.net/downloads/busybox-1.36.1.tar.bz2
BUSYBOX_SHA256=b8cc24c9574d809e7279c3be349795c5d5ceb6fdf19ca709f80cde50e47de314

# ---- cross toolchains ----
# The plain feature set's corpus toolchain (Ubuntu gcc-13 cross packages).
# CC= is pinned to the versioned gcc-13 everywhere: the corpus is built with
# g++-13, and an unversioned riscv64-linux-gnu-gcc may be a different major.
RISCV64_CXX=riscv64-linux-gnu-g++-13
RISCV64_CC=riscv64-linux-gnu-gcc-13
RISCV64_AS=riscv64-linux-gnu-as
RISCV64_OBJDUMP=riscv64-linux-gnu-objdump

# The GCC 16 riscv64 toolchain prefix.  Load-bearing for exactly two things,
# in EVERY feature set: the guest kernel CC (the CONFIG_RISCV_USER_CFI Kconfig
# gate is a cc-option probe that gcc-13 fails, after which the symbol silently
# vanishes) and the armed feature sets' corpus toolchain (gcc-13 emits no
# lpad/sspush).  The prefix ENDS IN `-` (gcc/g++/as/objdump append to it
# directly).  An exported RISCV64_GNU_PREFIX wins; empty here means "resolve
# against the workspace layout" - the consumers try the workspace's installed
# toolchain (../../../../riscv/bin/ relative to the venue) and fail with
# install guidance when neither exists.
: "${RISCV64_GNU_PREFIX:=}"

# The GCC SOURCE root whose gcc/ sub-tree the musl-CFI staging builds its
# target gcc/libgcc/libstdc++ from.  Load-bearing only for the musl-backed
# feature sets (zicfilp, both).  Empty means "resolve against the workspace
# layout" - the consumers try <venue>/../../../../riscv-gnu-toolchain/gcc
# (venue/<...>/XiangShanLab/external-contribution-project/memory-safety/
# venue -> the workspace root) - and an exported value wins.  The staging
# dies unless <src>/gcc/BASE-VER equals the cross g++'s reported version, so a
# wrong source tree fails before any build.
: "${GCC_TOOLCHAIN_SRC:=}"

# ---- the bench token this venue runs under ----
# The registry's skip rows are written against this token, and the guest image
# is the same cross build as the plain riscv64 platform - only the interpreter
# (and, for the armed feature sets, the corpus build class) differs.
BENCH_ARCH=riscv64
BENCH_TOKEN=riscv64

# ---- bounds (seconds); a pre-set value in the environment survives ----
: "${NEMU_TIMEOUT:=3600}"    # the boot driver's inner NEMU bound
: "${DEPLOY_TIMEOUT:=7200}"  # the driver's outer bound per deploy leg

# ---- reproducibility identity pins (kernel/busybox/image bytes) ----
KBUILD_BUILD_TIMESTAMP="Tue Oct 12 00:00:00 UTC 2026"
KBUILD_BUILD_USER=cpu-sec-bench-nemu
KBUILD_BUILD_HOST=cpu-sec-bench-nemu
SOURCE_DATE_EPOCH=1791763200
