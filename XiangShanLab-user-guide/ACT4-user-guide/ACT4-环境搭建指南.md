# ACT4 环境搭建指南

ACT4 是 RISC-V 架构认证测试框架。它按待测处理器支持的指令扩展挑选测试，用 [RISC-V Sail 参考模型](https://github.com/riscv/sail-riscv) 算出预期值，再把这些值编进测试程序。测试程序在处理器上运行时，会自动把实际结果和预期值作比较。

<a name="hello-act4"></a>

## 用 Hello ACT4 检查基础环境

先在 Linux 终端里编译一个独立的 RV64 裸机程序 `hello-act4.S`。物理机、虚拟机和远程开发机都可以，手边没有 RISC-V 开发板也能做这个练习。

Sail 是一种描述指令行为的语言。用它写成的 RISC-V 参考模型可以直接运行刚编译好的程序。先用默认配置跑一次，再加载 ACT4 的 `sail.json` 跑同一个文件。**两次都看到 `Hello ACT4!`、`SUCCESS` 和退出码 `0`**，就说明工具链能生成可运行的程序，Sail 也能读取这份配置。

## 1. 工具清单

先按第 2 节准备源码。Ubuntu 用户可以按第 3 节用 `apt` 安装交叉工具链，也可以直接使用第 4 节的 Docker 镜像。已有开发环境时，在准备编译的终端里核对下表。使用 Docker 时，进入容器后再检查。

| 工具 | 用途 | 检查命令 |
| --- | --- | --- |
| GNU Make | 按示例的 Makefile 编译 | `make --version` |
| RISC-V GCC | 将汇编源文件编译、链接成 RV64 裸机程序 | `riscv64-unknown-elf-gcc --version` |
| RISC-V Binutils | 提供链接器和查看 ELF 的工具 | `riscv64-unknown-elf-readelf --version` |
| RISC-V Sail 模拟器 | 执行程序，读取 ACT4 的 RV64 配置 | `sail_riscv_sim --version` |

能显示版本号，就说明当前终端找得到工具。至于编译出的程序能不能用，要看第 5 节的文件检查和第 6 节的运行结果。

示例的 Makefile 默认使用 GCC。已有 LLVM 工具链的同学也可以用 Clang 编译，用 `llvm-readelf` 和 `llvm-objdump` 查看结果。使用 GNU 工具链就不用再装 LLVM。编译和运行 Hello ACT4 用不到 Python。

## 2. 获取源码和示例文件

### 2.1 先 Fork 两个仓库，再克隆到本地

分别打开 [OpenXiangShan/XiangShanLab](https://github.com/OpenXiangShan/XiangShanLab) 和 [XiangShanLab/riscv-arch-test](https://github.com/XiangShanLab/riscv-arch-test)。前者存放本指南和 Hello ACT4 示例，后者提供 ACT4 框架和第 6.2 节要用的 Sail 配置。

在两个仓库的页面上分别点击右上角的 **Fork**。将 **Owner** 设为自己的 GitHub 账号，保留原仓库名。为了保留所有分支，取消勾选只复制默认分支的选项，再点击 **Create fork**。已经 Fork 过的仓库可以直接使用。

在 Linux 终端进入准备存放两个仓库的目录，把 `your-github-username` 换成自己的 GitHub 用户名，再从个人账号下克隆。已经克隆过的仓库可以跳过对应的命令。

```bash
GITHUB_USER=your-github-username
git clone "git@github.com:${GITHUB_USER}/XiangShanLab.git"
git clone "git@github.com:${GITHUB_USER}/riscv-arch-test.git"
```

用 `ACT4_ROOT` 记录 `riscv-arch-test` 的绝对路径，再进入本指南所在的目录。如果两个仓库放在不同位置，按实际路径调整这两条命令。

```bash
export ACT4_ROOT="$PWD/riscv-arch-test"
cd XiangShanLab/XiangShanLab-user-guide/ACT4-user-guide
```

后面的命令都在 `ACT4-user-guide` 目录执行。编译结果保存在 `build/hello-act4/`，用到 Sail 配置时通过 `$ACT4_ROOT` 访问另一个仓库。

### 2.2 检查配置和示例

```bash
ls "$ACT4_ROOT/config/sail/sail-rv64-max/sail.json"
ls examples/hello-act4/hello-act4.S examples/hello-act4/link.ld examples/hello-act4/Makefile
```

`sail.json` 是供 Sail 运行 RV64 测试的配置文件。[hello-act4.S](./examples/hello-act4/hello-act4.S) 是汇编源文件，[link.ld](./examples/hello-act4/link.ld) 指定程序在内存中的位置，[Makefile](./examples/hello-act4/Makefile) 保存 GCC 编译选项。

<details>
<summary>只有这份文档时，如何创建 Hello ACT4 示例？</summary>

在 `ACT4-user-guide` 下创建示例目录，再按下面的路径保存三个文件。已有这些文件时可以跳过。

```bash
mkdir -p examples/hello-act4
```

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

文件名是 `Makefile`，没有扩展名。复制时保留命令行开头的 Tab 制表符。如果编辑器自动把 Tab 换成了空格，请先关闭这个设置。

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

保存后再次运行上面的 `ls`，确认三个文件都能找到。注意 `hello-act4.S` 末尾的 `S` 是大写。

</details>

## 3. 在 Linux 上安装工具（使用 Docker 可跳过）

### 3.1 安装 Make、RISC-V GCC 和 Binutils

在 Ubuntu 终端里执行下面两条命令。`make` 读取示例的编译规则，`gcc-riscv64-unknown-elf` 提供裸机交叉编译器，`binutils-riscv64-unknown-elf` 提供链接器、`readelf` 和 `objdump`。

```bash
sudo apt update
sudo apt install -y make gcc-riscv64-unknown-elf binutils-riscv64-unknown-elf
```

安装后直接检查。通过 `apt` 安装的工具通常已经在 `PATH` 里。

```bash
make --version
riscv64-unknown-elf-gcc -dumpmachine
riscv64-unknown-elf-readelf --version
riscv64-unknown-elf-objdump --version
```

第一条命令应显示 `GNU Make`，第二条输出 `riscv64-unknown-elf`。后两条分别显示 `GNU readelf` 和 `GNU objdump` 的版本。Ubuntu 24.04 提供的 GCC 13.2 和 Binutils 2.42 已经能编译这个示例。

如果 `apt` 提示找不到交叉工具链，在 Ubuntu 24.04 上先检查是否启用了 `universe` 软件源。没有安装权限的读者可以使用服务器已有的工具，或按第 4 节进入容器。

### 3.2 检查 Sail

```bash
sail_riscv_sim --version
```

查看 ACT4 配置文件中的 `$schema`，核对它和 Sail 版本是否一致。

```bash
head -n 3 "$ACT4_ROOT/config/sail/sail-rv64-max/sail.json"
```

如果两者一致，直接到第 5 节。Ubuntu 24.04 的默认软件源里没有这个模拟器。如果提示 `command not found`，或版本不匹配，可以按下面的步骤下载 Sail，也可以用第 4 节的镜像。

<details>
<summary>在 Linux 上手动安装 Sail</summary>

先确认 Linux 主机的架构。

```bash
uname -m
```

如果配置指向 `releases/download/0.16/`，就选 [Sail 0.16](https://github.com/riscv/sail-riscv/releases/tag/0.16)。如果指向 `0.17.1`，将下面下载地址中的 `0.16` 换成 `0.17.1`。示例适用于 `x86_64`，使用 `aarch64` 的读者需选对应架构的压缩包。

缺少下载或解压工具时，先用 `apt` 安装。

```bash
sudo apt install -y curl ca-certificates tar gzip
```

把 Sail 解压到主目录下的 `act4-tools/sail`，当前终端可以留在 `ACT4-user-guide` 目录。

```bash
mkdir -p "$HOME/act4-tools/sail"
curl -fL --retry 3 -o "$HOME/act4-tools/sail.tar.gz" \
  https://github.com/riscv/sail-riscv/releases/download/0.16/sail-riscv-Linux-x86_64.tar.gz
```

等下载成功后，再解压并让当前终端找到模拟器。

```bash
tar -xzf "$HOME/act4-tools/sail.tar.gz" -C "$HOME/act4-tools/sail" --strip-components=1
export PATH="$HOME/act4-tools/sail/bin:$PATH"
sail_riscv_sim --version
```

确认输出的版本号与所选版本一致。下次打开终端时，重新执行上面的 `export` 命令即可。

</details>

## 4. 用 Docker 提供编译环境（可选）

### 4.1 检查 Docker 引擎

在存放源码的机器上检查 Docker 连接。

```bash
docker version
```

同时看到 `Client` 和 `Server` 就可以拉取镜像。如果只有 `Client`，先检查 Docker 引擎是否启动。

- 使用 Docker Desktop 时，打开应用，或在支持 Desktop CLI 的版本中运行 `docker desktop start`。
- 使用由 systemd 管理的 Linux Docker Engine 时，可以运行 `sudo systemctl start docker`。共享服务器上遇到 `permission denied`，请联系管理员确认使用方式。

引擎启动后再执行一次 `docker version`。虚拟机和宿主机可能连接不同的引擎，拉取镜像和启动容器要使用同一个引擎。

### 4.2 按源码版本选择镜像

[ACT4 官方镜像](https://github.com/orgs/riscv/packages/container/package/act4-build) 的地址是 `ghcr.io/riscv/act4-build`，支持 `linux/amd64` 和 `linux/arm64`。镜像提供编译器和 Sail，两个仓库的源码由第 2 节准备。

先看本地 ACT4 的提交和配置文件开头的 `$schema`。

```bash
git -C "$ACT4_ROOT" rev-parse HEAD
head -n 3 "$ACT4_ROOT/config/sail/sail-rv64-max/sail.json"
```

在 [镜像版本列表](https://github.com/orgs/riscv/packages/container/act4-build/versions) 查找对应的标签。下面两种选法用一种即可。**如果提交号以 `e8cf0a916` 开头，配置指向 Sail `0.16`，优先使用对应的镜像。**

```bash
export ACT4_IMAGE=ghcr.io/riscv/act4-build:sha-e8cf0a91675dc71f6c32dbf445c638052a794023
```

如果没有对应的标签，可以先试 `latest`。这个标签会更新，拉取后要核对 Sail 版本。

```bash
export ACT4_IMAGE=ghcr.io/riscv/act4-build:latest
```

在同一个终端里拉取选好的镜像。

```bash
docker pull "$ACT4_IMAGE"
docker image ls ghcr.io/riscv/act4-build
docker run --rm "$ACT4_IMAGE" sail_riscv_sim --version
```

列表里应出现所选标签。把最后一条命令的输出和 `$schema` 中的版本对照。比如，配置需要 `0.16`，镜像提供的是 `0.17.1`，直接运行示例可能成功，加上配置文件却会报错。这时换用匹配的镜像，或回到 Linux 主机，按第 3.2 节安装对应版本的 Sail。

### 4.3 挂载示例和 ACT4 源码

在 `ACT4-user-guide` 目录启动容器。当前目录挂载到 `/guide`，用来保存编译结果。运行示例只需读取 ACT4 的配置，把 `riscv-arch-test` 只读挂载到 `/act4` 即可。Docker 引擎需要能访问这两个路径。

```bash
docker run --rm -it \
  --user "$(id -u):$(id -g)" \
  --mount "type=bind,source=$PWD,target=/guide" \
  --mount "type=bind,source=$ACT4_ROOT,target=/act4,readonly" \
  --env ACT4_ROOT=/act4 \
  --workdir /guide \
  "$ACT4_IMAGE" bash
```

进入容器后检查目录和文件。

```bash
pwd
ls "$ACT4_ROOT/config/sail/sail-rv64-max/sail.json"
ls examples/hello-act4/hello-act4.S examples/hello-act4/link.ld examples/hello-act4/Makefile
```

`pwd` 应显示 `/guide`。确认能看到 `sail.json` 和三个示例文件后，在容器里核对第 1 节的工具清单，再继续第 5 节。退出容器后，编译结果仍保留在宿主机的 `ACT4-user-guide/build/hello-act4/` 下。

## 5. 编译 Hello ACT4

编译前，`hello-act4.S` 是一份可以直接阅读的汇编源码。编译、链接后，Sail 加载的是 `hello-act4.elf`。ELF（Executable and Linkable Format）是这个可执行文件的格式，文件里记录了机器指令、要打印的字符串和程序入口地址。

在 `ACT4-user-guide` 目录执行命令，容器内对应 `/guide`。下面的 GCC 命令和 Makefile 使用相同的编译选项，选一种方式即可。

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

如果出现 `Schema conformance check failed`，按第 3.2 节核对版本。例如，用 Sail `0.17.1` 加载第 3.2 节中对应 `0.16` 的配置时就会报这个错。

再次看到 `Hello ACT4!`、`SUCCESS` 和退出码 `0`，说明当前版本的 Sail 能读取这份配置并运行示例。

**Hello ACT4 只检查基础环境。** 程序打印完字符串就报告成功。这个示例没有调用 ACT4 框架生成测试，也没有检查处理器执行指令的结果。

## 7. 改一句问候语再运行（可选）

如果重新打开了终端，按第 2.1 节设置 `ACT4_ROOT` 并进入指南目录。如果手动安装过 Sail，再执行一次第 3.2 节的 `export PATH`。使用容器时，按第 4.2 节设置 `ACT4_IMAGE`，再执行第 4.3 节的 `docker run`。

试着把 `examples/hello-act4/hello-act4.S` 里的 `Hello ACT4!` 改成 `Hello RISC-V!`，保存后在 `ACT4-user-guide` 目录编译并运行。

```bash
make -C examples/hello-act4 && sail_riscv_sim build/hello-act4/hello-act4.elf
```

`&&` 表示编译成功后才启动 Sail。看到新的问候语，就说明 Make 已经把修改编进了 ELF。

## 8. 运行出错时

| 现象 | 先检查什么 |
| --- | --- |
| 找不到 `sail.json` | 确认 `$ACT4_ROOT` 指向 `riscv-arch-test`，并按第 2.2 节检查配置路径。使用 Docker 时按第 4.3 节核对 `/act4` 的挂载路径 |
| 提示 `command not found` | 用 `command -v` 检查实际命令名和 `PATH`。容器里的工具要在容器内调用 |
| Make 提示 `No makefile found` 或找不到 `link.ld` | 在 `ACT4-user-guide` 目录检查第 2.2 节的三个示例文件，确认 `Makefile` 没有 `.txt` 后缀 |
| Make 报 `missing separator` | 在示例 `Makefile` 里用 Tab 缩进 `mkdir` 和编译命令，检查编辑器是否把 Tab 转成了空格 |
| 模拟器打不开 ELF | 按第 5.3 节检查文件头。文件缺失时，回看编译或链接时的第一条错误 |
| 模拟器退出了，却没看到问候语 | 确认加载的是刚生成的 ELF，并检查模拟器能否通过 HTIF 输出字符 |
| `Schema conformance check failed` | 按第 3.2 节比较 Sail 版本和 `$schema`。使用 Docker 时在容器内检查 |

## 接着在 NPC 上跑 ADD 测试

如果你的 NPC 已经能跑通 `ysyx-workbench` 自带的 `am-kernels/tests/cpu-tests`，可以接着读[《在自己的 ysyx NPC 上运行 ACT4 RV32I》](./npc运行ACT4指南.md)。

刚才的 `hello-act4.elf` 是 RV64 程序，不能直接放到 RV32I 的 NPC 上运行。下一篇会按 NPC 的配置生成 RV32I 测试，由 Sail 算出预期值，再由 NPC 执行测试，通过串口打印结果。

两篇教程可以共用同一份 `riscv-arch-test` 源码。如果用了 Docker，先输入 `exit` 回到宿主机。在第 2.1 节设置过 `ACT4_ROOT` 的终端里，可以把下一篇的 `export ACT_ROOT="PATH/TO/ACT4"` 换成 `export ACT_ROOT="$ACT4_ROOT"`。

NPC 的 Makefile 会调用 `$ACT_ROOT/.venv/bin/act`。如果这个文件还不存在，先按[仓库的环境要求](https://github.com/XiangShanLab/riscv-arch-test/blob/act4/README.md#prerequisites)准备框架依赖。按下一篇配好 NPC 后，在 `am-kernels/tests/act4-tests` 目录执行 `make run ALL=add`，检查终端里能否看到 `PASS  add`。
