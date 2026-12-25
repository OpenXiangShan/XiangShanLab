# ACT4 环境搭建指南

ACT4 是 RISC-V 架构认证测试框架。它按待测处理器支持的指令扩展挑选测试，用 [RISC-V Sail 参考模型](https://github.com/riscv/sail-riscv) 算出预期值，再把这些值编进测试程序。测试程序在处理器上运行时，会自动把实际结果和预期值作比较。

<a name="hello-act4"></a>

## 用 Hello ACT4 检查基础环境

先装好 ACT4 和下一篇要用的测试工具，再编译一个独立的 RV64 裸机程序 `hello-act4.S`。整个练习都能在 Linux 上完成，不需要 RISC-V 开发板。

Sail 是一种描述指令行为的语言。用它写成的 RISC-V 参考模型可以直接运行刚编译好的程序。先用默认配置跑一次，再加载 ACT4 的 `sail.json` 跑同一个文件。**两次都看到 `Hello ACT4!`、`SUCCESS` 和退出码 `0`**，就说明工具链能生成可运行的程序，Sail 也能读取这份配置。

## 1. 工具清单

下面的命令在 Linux 的 Bash 终端里执行，物理机、虚拟机、远程开发机和 WSL 都可以。安装命令以 **Ubuntu 24.04、x86-64** 为例。

表中标有“本例”的版本供核对环境时参考。换了 ACT4 分支，先按第 3.1 节确认版本要求。完成第 4.1 节后，再在 `riscv-arch-test` 根目录执行以 `mise exec` 开头的命令。

| **工具** | **用途** | **检查命令** |
| ------ | ------ | -------- |
| Git | 克隆仓库、应用测试补丁 | `git --version`（本例 2.43） |
| GNU Make | 编译示例、调用 ACT4 | `make --version`（本例 4.3） |
| 主机 G++ | 编译 Spike、Verilator 和覆盖模型 | `g++ --version`（本例 13.3，支持 C++20） |
| RISC-V 裸机 GCC | 编译、链接 RV64 测试程序 | `riscv64-unknown-elf-gcc -dumpfullversion`（15 及以上，本例 16.1.0） |
| RISC-V Binutils | 查看 ELF 文件头和机器指令 | `riscv64-unknown-elf-readelf --version`（与交叉编译器配套，本例 2.47） |
| Sail 模拟器 | 计算预期值、运行自检程序 | `sail_riscv_sim --version`（须与源码指定的版本一致，本例为 0.17.1） |
| mise | 按仓库配置安装开发工具 | `mise --version`（2026.11.0 及以上） |
| uv | 管理 Python 环境和依赖 | `mise exec -- uv --version`（本例指定 0.13.17） |
| Python | 运行测试生成器和 ACT4 框架 | `mise exec -- uv run python --version`（框架要求 3.11 及以上，本例指定 3.15） |
| ACT4 和 UDB | 读取目标配置、生成自检程序 | `mise exec -- uv pip show act riscv-udb`（本例分别为 0.3.0 和 0.1.0a0） |
| Spike | 用另一个指令集模拟器复核自检程序 | `spike --help`（检查能否启动）<br>`git -C "$TOOLS/riscv-isa-sim" rev-parse --short HEAD`（按第 4.2 节编译时，提交号以 `df96bd6` 开头） |
| Verilator | 根据 Sail 的执行记录统计功能覆盖率 | `verilator --version` 和 `verilator_coverage --version`（两者版本一致，本例 5.054） |
| prek | 运行仓库配置的代码检查 | `mise exec -- prek --version`（本例指定 0.6.1） |
| Docker（可选） | 从官方镜像获取 GCC 和 Sail | `docker version` |

## 2. 获取源码和示例文件

<a id="paths"></a>

### 2.1 先 Fork 两个仓库，再克隆到本地

Ubuntu 上先安装基础工具。这里的 `build-essential` 用来编译主机程序，RISC-V 交叉编译器在第 3.2 节单独安装。

```bash
sudo apt update
sudo apt install git build-essential make curl ca-certificates tar gzip xz-utils unzip python3
```

在 GitHub 上分别 Fork [XiangShanLab/riscv-arch-test](https://github.com/XiangShanLab/riscv-arch-test) 和 [OpenXiangShan/XiangShanLab](https://github.com/OpenXiangShan/XiangShanLab)。前者是 ACT4 框架，后者存放课程和示例。

在两个仓库的页面上分别点击右上角的 **Fork**。将 **Owner** 设为自己的 GitHub 账号，保留原仓库名。为了保留所有分支，取消勾选只复制默认分支的选项，再点击 **Create fork**。已经 Fork 过的仓库可以直接使用。

在 Linux 终端进入准备存放两个仓库的目录，把 `your-github-username` 换成自己的 GitHub 用户名，再从个人账号下克隆。已经克隆过的仓库可以跳过对应的命令。

```bash
GITHUB_USER=your-github-username
git clone "git@github.com:${GITHUB_USER}/riscv-arch-test.git"
git clone "git@github.com:${GITHUB_USER}/XiangShanLab.git"
```

用 `ACT4_ROOT` 记录框架仓库的位置，用 `GUIDE` 记录本指南所在的目录。如果两个仓库放在不同位置，按实际路径调整这两条命令。

```bash
export ACT4_ROOT="$PWD/riscv-arch-test"
export GUIDE="$PWD/XiangShanLab/XiangShanLab-user-guide/ACT4-user-guide"
```

### 2.2 检查配置和示例

先检查 `$GUIDE/examples/` 下的 Hello ACT4 示例和 FMA 补丁，再进入框架仓库检查 Sail 配置。

```bash
ls "$GUIDE"/examples/hello-act4/{hello-act4.S,link.ld,Makefile}
ls "$GUIDE/examples/fma-nv.patch"
cd "$ACT4_ROOT"
ls config/sail/sail-rv64-max/sail.json
```

`sail.json` 是供 Sail 运行 RV64 测试的配置文件。[hello-act4.S](./examples/hello-act4/hello-act4.S) 是汇编源文件，[link.ld](./examples/hello-act4/link.ld) 指定程序在内存中的位置，[Makefile](./examples/hello-act4/Makefile) 保存 GCC 编译选项。

[fma-nv.patch](./examples/fma-nv.patch) 是下一篇要用的测试补丁。这一步只检查文件路径，等环境配好后再应用补丁。

<details>
<summary>查看 Hello ACT4 的汇编、链接脚本和 Makefile</summary>

以下是仓库中三个文件的内容。汇编从 `_start` 开始执行，链接脚本决定入口地址，Makefile 保存交叉编译器的选项。

**`examples/hello-act4/hello-act4.S`**

```asm
# SPDX-License-Identifier: Apache-2.0
# Minimal RV64 program for checking the ACT4 Sail environment.

.section .text.init
.globl _start
.type _start, @function
_start:
  la sp, stack_top
  call main
.Lhalt:
  j .Lhalt

.type main, @function
main:
  la t0, hello_message
.Lwrite:
  lbu t1, 0(t0)
  beqz t1, .Lpass
  la t2, tohost
  sw t1, 0(t2)
  li t1, 0x01010000
  sw t1, 4(t2)
  addi t0, t0, 1
  j .Lwrite
.Lpass:
  la t2, tohost
  li t1, 1
  sw t1, 0(t2)
  sw zero, 4(t2)
  j .Lhalt

.section .rodata
.align 3
hello_message:
  .asciz "Hello ACT4!\n"

.section .bss
.align 12
stack_space:
  .skip 4096
stack_top:

.section .tohost, "aw", @progbits
.align 3
.globl tohost
tohost:
  .dword 0
.globl fromhost
fromhost:
  .dword 0
```

**`examples/hello-act4/link.ld`**

```ld
/* SPDX-License-Identifier: Apache-2.0 */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  ram (rwx) : ORIGIN = 0x80000000, LENGTH = 0x80000000
}

SECTIONS
{
  .text.init : { KEEP(*(.text.init)) } > ram
  .text : { *(.text .text.*) } > ram
  .rodata : { *(.rodata .rodata.*) } > ram
  .data : { *(.data .data.*) } > ram
  .bss (NOLOAD) : { *(.bss .bss.*) *(COMMON) } > ram
  .tohost : ALIGN(8) { KEEP(*(.tohost)) } > ram
  /DISCARD/ : { *(.comment) *(.note*) }
}
```

**`examples/hello-act4/Makefile`**

Makefile 里两条命令的行首用 Tab 缩进。

```makefile
# SPDX-License-Identifier: Apache-2.0

CC = riscv64-unknown-elf-gcc
ELF := ../../build/hello-act4/hello-act4.elf

.PHONY: all
all: $(ELF)

$(ELF): hello-act4.S link.ld Makefile
	mkdir -p $(@D)
	$(CC) -march=rv64im_zicsr -mabi=lp64 \
		-nostdlib -nostartfiles -ffreestanding -Wl,--build-id=none \
		-T link.ld -o $@ $<
```

</details>

## 3. 安装 RISC-V 交叉工具链和 Sail

### 3.1 先用源码确定版本

在上一步进入的 `riscv-arch-test` 根目录执行下面的命令。

```bash
git branch --show-current
git rev-parse --short HEAD
grep -E '^REQUIRED_(GCC|SAIL)' framework/src/act/config.py
head -n 3 config/sail/sail-rv64-max/sail.json
cat .python-version .mise.toml
```

本例使用 [`act4` 分支的 fc51dd1aa](https://github.com/XiangShanLab/riscv-arch-test/tree/fc51dd1aafc0a62db8c816a471cee45870bb09a2)。在 `config.py` 中能查到这两行。

```text
REQUIRED_SAIL_VERSION = "0.17.1"
REQUIRED_GCC_MAJOR_VERSION = 15
```

GCC 的主版本可以更高。Sail 要同时对得上 `REQUIRED_SAIL_VERSION` 和 `sail.json` 开头的 `$schema`。**任务指定了其他分支或提交时，按那份源码调整工具版本。** 如果两处 Sail 版本对不上，先确认配置文件和框架来自同一份源码。

### 3.2 选择安装方式

**本例需要 RISC-V 裸机 GCC 15 或更高版本。** Ubuntu 24.04 默认软件源里的交叉编译器版本偏低。这里直接安装下一篇测试也能用的工具链。两种安装方式选一种，完成后在当前 Linux 终端核对版本。

```bash
export TOOLS="$HOME/act4-tools"
mkdir -p "$TOOLS"
uname -m
```

**方法一　下载预编译工具**

下面的 GCC 包适用于 Ubuntu 24.04 的 `x86_64` 主机。其他系统请从 [RISC-V GNU 工具链发布页](https://github.com/riscv-collab/riscv-gnu-toolchain/releases)选择与主机匹配的 `riscv64-elf` 包。如果系统软件源已提供符合要求的裸机 GCC 和配套 Binutils，也可以直接用系统包。

```bash
mkdir -p "$TOOLS/gcc"
curl -fL --retry 3 https://github.com/riscv-collab/riscv-gnu-toolchain/releases/download/2026.10.29/riscv64-elf-ubuntu-24.04-gcc.tar.xz \
  -o "$TOOLS/gcc.tar.xz"
tar -xJf "$TOOLS/gcc.tar.xz" -C "$TOOLS/gcc" --strip-components=1
export PATH="$TOOLS/gcc/bin:$PATH"
```

从框架中读出 Sail 版本。确认打印的版本与第 3.1 节一致，再下载对应的[模拟器](https://github.com/riscv/sail-riscv/releases)。

```bash
SAIL_VERSION=$(awk -F'"' '/^REQUIRED_SAIL_VERSION =/ {print $2}' framework/src/act/config.py)
echo "$SAIL_VERSION"
mkdir -p "$TOOLS/sail-$SAIL_VERSION"
curl -fL --retry 3 \
  "https://github.com/riscv/sail-riscv/releases/download/$SAIL_VERSION/sail-riscv-Linux-$(uname -m).tar.gz" \
  -o "$TOOLS/sail-$SAIL_VERSION.tar.gz"
tar -xzf "$TOOLS/sail-$SAIL_VERSION.tar.gz" -C "$TOOLS/sail-$SAIL_VERSION" --strip-components=1
export PATH="$TOOLS/sail-$SAIL_VERSION/bin:$PATH"
```

<details>
<summary>方法二　从 ACT4 官方 Docker 镜像取出 GCC 和 Sail</summary>

先执行 `docker version`。能看到 `Client` 和 `Server` 就可以拉取镜像。只有 `Client` 时，使用 Docker Desktop 的同学先打开应用，使用 systemd 管理 Docker Engine 的同学可以执行 `sudo systemctl start docker`。

这里固定了一个包含 GCC 16.1.0 和 Sail 0.17.1 的镜像。任务需要其他版本时，从[官方镜像列表](https://github.com/orgs/riscv/packages/container/act4-build/versions)选取，再核对镜像内的版本。

```bash
ACT4_IMAGE=ghcr.io/riscv/act4-build@sha256:c0893b2657322e5d384cbbe69393305a42e9131f0bcb8a296e23c6051c096498
docker pull "$ACT4_IMAGE"
docker run --rm "$ACT4_IMAGE" riscv64-unknown-elf-gcc -dumpfullversion
docker run --rm "$ACT4_IMAGE" sail_riscv_sim --version
```

当 Linux 主机的架构和系统库与镜像兼容时，可以把两套工具复制到空目录。后续命令直接读写 Linux 上的源码和构建目录。

```bash
mkdir -p "$TOOLS/image"
CID=$(docker create "$ACT4_IMAGE" /bin/true)
docker cp "$CID:/opt/riscv" "$TOOLS/image/"
docker cp "$CID:/opt/sail" "$TOOLS/image/"
docker rm "$CID"
export PATH="$TOOLS/image/riscv/bin:$TOOLS/image/sail/bin:$PATH"
```

</details>

### 3.3 核对当前终端使用的工具

```bash
command -v riscv64-unknown-elf-gcc sail_riscv_sim
riscv64-unknown-elf-gcc -dumpmachine
riscv64-unknown-elf-gcc -dumpfullversion
riscv64-unknown-elf-readelf --version
sail_riscv_sim --version
```

目标应为 `riscv64-unknown-elf`。本例的 GCC 输出 `16.1.0`，Sail 输出 `0.17.1`。如果版本仍然偏低，看第一条命令打印的路径，确认新装的工具目录排在 `PATH` 前面。

## 4. 配置 ACT4 框架和测试工具

### 4.1 安装 ACT4 和 Python 依赖

ACT4 用 RISC-V 统一数据库（UDB）读取待测处理器支持的指令扩展和参数。uv 会一并安装 UDB 和框架的 Python 依赖。

这份源码要求 mise 至少为 `2026.11.0`，`.mise.toml` 指定了 uv `0.13.17`，`.python-version` 指定了 Python `3.15`。已有符合要求的 mise 时，跳过安装，直接检查版本。

```bash
curl -fsSL https://mise.jdx.dev/install.sh | sh
export PATH="$HOME/.local/bin:$PATH"
mise --version
```

先看一遍 `.mise.toml` 中的工具和任务，确认信任这份配置后再执行下面的命令。第一次安装需要联网。

```bash
cd "$ACT4_ROOT"
mise trust .mise.toml
mise install
mise exec -- uv --version
mise exec -- uv sync --locked
mise exec -- uv run python --version
mise exec -- uv run act --help
```

`mise install` 按仓库配置安装 uv、prek 和 ShellCheck。`uv sync --locked` 根据锁文件准备 `.venv`，其中包括 ACT4、测试生成器和 `riscv-udb`。看到 `Usage: act` 和 `--test-dir` 等参数，就可以从 Makefile 调用框架了。其他分支的依赖可能不同，可以对照该分支 [README 中的 Prerequisites](https://github.com/XiangShanLab/riscv-arch-test/blob/act4/README.md#prerequisites)。

### 4.2 准备 Spike 和 Verilator

下一篇会用 Spike 复核浮点测试，用 Verilator 生成覆盖报告。先在框架仓库根目录检查已有的工具。

```bash
grep '^SPIKE_COMMIT=' .github/scripts/install-spike.sh
spike --help
verilator --version
verilator --help | grep -E 'coverage-user|coverage-merge-instances'
command -v verilator verilator_coverage
```

提示 `command not found` 时，展开下面对应的安装步骤。`spike --help` 只能确认工具能启动。共享服务器上的 Spike 如果不支持本次配置里的指令扩展，按下面的方法编译仓库指定的版本。Verilator 需要支持上面的两个覆盖选项，`verilator` 和 `verilator_coverage` 应来自同一套安装。再执行一次 `verilator_coverage --version`，确认能调用生成报告的程序。

<details>
<summary>安装与 ACT4 配套的 Spike</summary>

先从 ACT4 的安装文件里读出提交号。本例以 `df96bd6` 开头。任务另有指定时，用对应的提交号替换 `SPIKE_COMMIT`。

```bash
sudo apt install device-tree-compiler libboost-regex-dev libboost-system-dev libboost-dev
cd "$ACT4_ROOT"
SPIKE_COMMIT=$(awk -F'"' '/^SPIKE_COMMIT=/ {print $2}' .github/scripts/install-spike.sh)
echo "$SPIKE_COMMIT"
git clone https://github.com/riscv/riscv-isa-sim.git "$TOOLS/riscv-isa-sim"
cd "$TOOLS/riscv-isa-sim"
git checkout "$SPIKE_COMMIT"
git submodule update --init --recursive
mkdir -p build
cd build
../configure --prefix="$TOOLS/spike"
make -j2
make install
export PATH="$TOOLS/spike/bin:$PATH"
cd "$ACT4_ROOT"
spike --help
```

</details>

<details>
<summary>从源码安装 Verilator 5.054</summary>

若任务指定了其他版本，把 `v5.054` 换成对应的发布标签。编译时使用主机的 C++ 编译器。

```bash
sudo apt install autoconf flex bison help2man perl libfl-dev zlib1g-dev ccache
git clone -b v5.054 https://github.com/verilator/verilator.git "$TOOLS/verilator"
cd "$TOOLS/verilator"
autoconf
./configure --prefix="$TOOLS/verilator-install"
make -j2
make install
export PATH="$TOOLS/verilator-install/bin:$PATH"
cd "$ACT4_ROOT"
verilator --version
command -v verilator verilator_coverage
verilator_coverage --version
```

</details>

<a id="resume"></a>

<details>
<summary>重新打开终端时，怎样恢复工具路径？</summary>

在两个仓库的上一级目录重新执行第 2.1 节的两条 `export` 命令，再执行 `cd "$ACT4_ROOT"`。按第 3.2 节设置 `TOOLS`。使用预编译工具时，还要重新读出 `SAIL_VERSION`。最后按所选安装方式，重新执行第 3.2 节和第 4 节里的 `export PATH` 命令，无需重新安装工具。

</details>

## 5. 编译 Hello ACT4

编译前，`hello-act4.S` 是一份可以直接阅读的汇编源码。编译、链接后，Sail 加载的是 `hello-act4.elf`。ELF（Executable and Linkable Format）是这个可执行文件的格式，文件里记录了机器指令、要打印的字符串和程序入口地址。

先从框架仓库切换到指南目录。第 5 至 7 节都在这个目录下操作。

```bash
cd "$GUIDE"
```

下面的 GCC 命令和 Makefile 使用相同的编译选项，选一种方式即可。

### 5.1 第一次编译，看看 GCC 做了什么

想直接生成可执行文件，可以跳到第 5.2 节。手动编译时先创建输出目录，再把下面的 GCC 命令完整复制到终端。

```bash
mkdir -p build/hello-act4
```

```bash
riscv64-unknown-elf-gcc \
  -march=rv64im_zicsr \
  -mabi=lp64 \
  -nostdlib \
  -nostartfiles \
  -ffreestanding \
  -Wl,--build-id=none \
  -T examples/hello-act4/link.ld \
  -o build/hello-act4/hello-act4.elf \
  examples/hello-act4/hello-act4.S
```

`-march` 指定目标指令集，`-mabi` 指定程序使用的调用约定。这个程序自己定义了入口 `_start`，不需要标准库和启动文件。`-T` 指定的 `link.ld` 让链接器把程序放到 `0x80000000`。编译成功后，`-o` 指定的路径下会出现 `hello-act4.elf`。

### 5.2 用 Makefile 一条命令编译

上面的 GCC 选项已经写进 [examples/hello-act4/Makefile](./examples/hello-act4/Makefile)。以后改完源文件，回到 `ACT4-user-guide` 目录执行这一条命令即可。

```bash
make -C examples/hello-act4
```

`-C` 让 Make 在示例目录里读取编译规则。它会自动创建输出目录，生成的文件仍是 `build/hello-act4/hello-act4.elf`。如果已经在 `examples/hello-act4/` 目录里，直接执行 `make` 即可。

修改 `hello-act4.S`、`link.ld` 或示例的 `Makefile` 后，下一次执行命令时 Make 会重新编译。文件都没变时，看到 `Nothing to be done for 'all'` 是正常的。想强制重新编译，执行 `make -B -C examples/hello-act4`。

<details>
<summary>使用已有的交叉编译器或 Clang</summary>

如果 RISC-V 裸机 GCC 安装在其他位置，可以通过 `CC` 指定它的路径。切换编译器时加上 `-B`，确保重新生成 ELF。将示例中的路径换成实际路径。

```bash
make -B -C examples/hello-act4 CC=/opt/riscv/bin/riscv64-unknown-elf-gcc
```

如果用支持 RV64 的 Clang 和 GNU ld，在 `ACT4-user-guide` 目录执行下面的命令。先生成目标文件 `hello-act4.o`，再把它链接成可执行文件。

```bash
mkdir -p build/hello-act4
```

```bash
clang --target=riscv64-unknown-elf -march=rv64im_zicsr -mabi=lp64 \
  -c examples/hello-act4/hello-act4.S -o build/hello-act4/hello-act4.o

riscv64-unknown-elf-ld -T examples/hello-act4/link.ld \
  -o build/hello-act4/hello-act4.elf build/hello-act4/hello-act4.o
```

</details>

### 5.3 检查 ELF 的架构和入口地址

用下面的命令查看刚生成的 ELF 文件头。如果你使用 LLVM，把命令开头换成 `llvm-readelf`。系统自带的 `readelf` 能识别 RISC-V 时也可以直接用。

```bash
riscv64-unknown-elf-readelf -h build/hello-act4/hello-act4.elf
```

找到这三个字段。`ELF64` 和 `RISC-V` 说明你生成了 64 位 RISC-V 程序，`0x80000000` 是程序开始执行的地址。

```text
Class:                             ELF64
Machine:                           RISC-V
Entry point address:               0x80000000
```

想看编译器生成了哪些指令，还可以反汇编。使用 LLVM 时，把下面的 `riscv64-unknown-elf-objdump` 换成 `llvm-objdump`。

```bash
riscv64-unknown-elf-objdump -d build/hello-act4/hello-act4.elf > build/hello-act4/hello-act4.objdump
head -n 20 build/hello-act4/hello-act4.objdump
```

找到 `<_start>` 左边的地址，核对它是否为 `0x80000000`。工具显示地址时可能省略 `0x` 或补上前导零。

## 6. 运行 Hello ACT4

### 6.1 先看程序能否打印问候语

使用 Sail 时，可以先用它的默认配置运行。紧接着执行 `echo $?`，查看上一条命令的退出状态。

```bash
sail_riscv_sim build/hello-act4/hello-act4.elf
echo $?
```

下面是 Sail 的一组示例输出，日志顺序可能不同。

```text
Hello ACT4!
HTIF located at 0x80002000
Entry point: 0x80000000
SUCCESS
0
```

**怎样判断这次运行成功？** 要同时检查字符输出和退出状态。

- 看到完整的 `Hello ACT4!`，说明 Sail 已经加载并执行了 ELF，程序通过 HTIF 输出的字符也到达了终端。
- 程序输出完字符串后，在 `.Lpass` 处向 `tohost` 写入成功状态。Sail 收到后报告 `SUCCESS`，接着执行的 `echo $?` 显示退出码 `0`。

HTIF 是主机与目标机之间的通信接口。示例通过 `tohost` 传递字符和退出状态。换用其他模拟器时，确认它支持 HTIF 控制台输出，并能将程序加载到 `0x80000000`。

### 6.2 检查 riscv-arch-test 的 Sail 配置

保持 ELF 不变，这次用 `--config` 加载 `riscv-arch-test` 当前分支提供的 `sail.json`。如果第 6.1 节运行成功，这一步却失败，可以优先检查配置文件的路径和版本。

```bash
sail_riscv_sim --version
head -n 3 "$ACT4_ROOT/config/sail/sail-rv64-max/sail.json"
sail_riscv_sim --config "$ACT4_ROOT/config/sail/sail-rv64-max/sail.json" build/hello-act4/hello-act4.elf
echo $?
```

如果出现 `Schema conformance check failed`，按第 3.1 节核对 `sail.json` 中的版本，再用第 3.3 节的命令确认当前终端调用了哪个 Sail。

再次看到 `Hello ACT4!`、`SUCCESS` 和退出码 `0`，说明当前版本的 Sail 能读取这份配置并运行示例。

**Hello ACT4 只检查基础环境。** 程序打印完字符串就报告成功。这个示例没有调用 ACT4 框架生成测试，也没有检查处理器执行指令的结果。

## 7. 改一句问候语再运行（可选）

试着把 `examples/hello-act4/hello-act4.S` 里的 `Hello ACT4!` 改成 `Hello RISC-V!`，保存后在 `ACT4-user-guide` 目录编译并运行。

```bash
make -C examples/hello-act4 && sail_riscv_sim build/hello-act4/hello-act4.elf
```

`&&` 表示编译成功后才启动 Sail。看到新的问候语，就说明 Make 已经把修改编进了 ELF。

## 8. 运行出错时

| 现象 | 先检查什么 |
| --- | --- |
| 找不到 `sail.json` | 确认 `$ACT4_ROOT` 指向 `riscv-arch-test`，并按第 2.2 节检查配置路径 |
| 提示 `command not found` | 用 `command -v` 检查实际命令名和 `PATH`。检查工具所在目录是否排在 `PATH` 前面 |
| Make 提示 `No makefile found` 或找不到 `link.ld` | 在 `ACT4-user-guide` 目录检查第 2.2 节的三个示例文件，确认 `Makefile` 没有 `.txt` 后缀 |
| Make 报 `missing separator` | 在示例 `Makefile` 里用 Tab 缩进 `mkdir` 和编译命令，检查编辑器是否把 Tab 转成了空格 |
| 模拟器打不开 ELF | 按第 5.3 节检查文件头。文件缺失时，回看编译或链接时的第一条错误 |
| 模拟器退出了，却没看到问候语 | 确认加载的是刚生成的 ELF，并检查模拟器能否通过 HTIF 输出字符 |
| `Schema conformance check failed` | 按第 3.1 节比较框架要求的 Sail 版本和 `$schema`，再按第 3.3 节检查实际版本 |

## 9. 运行第一个 ACT4 测试

Hello ACT4 打印出问候语，说明交叉编译器和 Sail 能配合工作。

下一步，我们要检查处理器执行浮点乘加指令 `fmadd.s` 时，有没有漏设无效操作标志 `NV`。

留在当前终端，接着读[《ACT4 测试运行指南》](./ACT4-测试运行指南.md)。先应用第 2.2 节里看到的 `fma-nv.patch`，再用 ACT4 生成自检程序。你可以在 Sail 和 Spike 的日志里核对测试结果，在覆盖报告里检查 16 组输入是否全部命中，最后把同一组测试放到香山上运行。

<details>
<summary>在 ysyx NPC 上练习 RV32I 的 ADD 测试</summary>

已经跑通 CPU-tests 的同学也可以读[《在自己的 ysyx NPC 上运行 ACT4 RV32I》](./npc运行ACT4指南.md)。沿用当前的框架仓库，把文中设置 `ACT_ROOT` 的命令换成 `export ACT_ROOT="$ACT4_ROOT"`。刚才编译的 `hello-act4.elf` 是 RV64 程序，给 RV32I 的 NPC 运行时需要按它的配置重新生成测试。

</details>
