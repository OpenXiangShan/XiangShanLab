# 基于 cpu-sec-bench 的香山内存安全测试

## 1. 项目基本信息

- **项目名称**：基于 cpu-sec-bench 的香山内存安全测试
- **项目简称**：memory-safety
- **项目类型**：`安全`
- **项目状态**：`可复现`
- **许可证**：GPL-3.0
- **最后核验日期**：2026-12-10

## 2. 项目简介

[cpu-sec-bench](https://github.com/comparch-security/cpu-sec-bench) 是一套跨平台的处理器安全测试基准，包含五个类别的测试样例。每个样例对目标平台发起一类典型的内存安全攻击，测试结果记录该攻击是否成功：

| 类别 | 内容 |
| --- | --- |
| `acc` | 内存访问控制（ASLR, IBT, GOT, 函数指针读取等） |
| `cfi` | 控制流完整性（返回地址劫持, 虚表伪造, 代码注入等） |
| `cpi` | 代码指针完整性 |
| `mss` | 空间内存安全（越界读写, 指针算术等） |
| `mts` | 时间内存安全（释放后使用等） |

本项目将上述基准部署在香山的指令级模拟器 NEMU 上运行。本目录附带完整的执行脚本（`venue/` 目录），依次完成测试程序的交叉编译、客户机镜像组装、NEMU 启动执行和结果汇总；使用者只需另行准备一份 cpu-sec-bench 源码（任意路径，只读使用）和两份已编译的 riscv64 系统模式 NEMU 解释器（任意路径），运行 `run_cpu_sec_bench_nemu.sh` 即可完成整个测试流程并输出分类统计结果。

在 ISA 基线之外，运行脚本还支持以 `--features` 选择四个测试条件：`none`（ISA 基线），`zicfiss`（声明支持影子栈），`zicfilp`（声明支持 landing pad），`both`（两者都声明支持）。每个条件不只是一个开关，而是一整套平台配置：设备树声明哪些扩展、测试程序怎么编译、保护返回地址还是间接跳转目标、用哪个解释器。因此两个条件之间的差异可能来自扩展本身，也可能来自编译方式的连带变化，对比报告对这两种来源分开解释。`run_security_matrix.sh` 一次跑完四个条件，`compare_security_results.py` 逐记录对比各条件相对基线阻断了哪些攻击，见下文"安全特性组合与对比"。

NEMU 是功能级 ISA 模拟器，只实现指令集行为，不包含微体系结构防御机制。因此本项目的测试结果反映的是 RISC-V ISA 层面的内存安全基线：哪些攻击能被体系结构机制（如页权限检查、ISA 安全扩展）阻止，哪些攻击在 ISA 层无法阻止。处理器微体系结构的防御能力评估（基于 RTL 或 Difftest 的场景）不在本项目范围内。

本项目面向香山安全与验证方向的研究人员，提供一条可复现, 可跨平台对比的内存安全基线。

## 3. 与 RISC-V, 香山和支撑项目的关系

- **RISC-V 关系**：测试集基于 RV64。基线条件（`none`）的测试程序由 riscv64 交叉工具链（Ubuntu gcc-13，RVA23U64 用户态）以普通方式编译；`zicfiss` 条件的测试程序由 GCC 16 工具链以 `-fcf-protection=full` 编译（动态链接 glibc，PIE）；`zicfilp` 与 `both` 条件的测试程序由 GCC 16 工具链针对静态 musl 1.2.6 用户态编译（`-fcf-protection=branch` 与 `-fcf-protection=full`，非 PIE）。客户机系统为 OpenSBI v1.9 + Linux 7.3.8；测试对象是 ISA 级的内存安全行为，包括页权限故障，信号语义和系统调用行为。
- **香山处理器关系**：`验证`，通过香山官方指令模拟器 NEMU 执行测试。
- **涉及的香山版本或 commit**：OpenXiangShan/NEMU。普通解释器与 CFI 解释器是同一上游源码树的两份构建：普通以 `riscv64-xs_defconfig` 构建，CFI 以 `riscv64-xs-cfi_defconfig` 构建（上游自带该 defconfig，与前一配置的差异仅数行）。所用 master 需为 2026-12-08 之后（此前版本不含 CFI，cfi defconfig 不存在）；验证所用版本为 `bec5a55198`。项目不直接依赖香山 RTL 仓库和 Difftest；两个解释器均不锁定版本，每次运行所用 commit 与二进制 sha256 均记录在结果中。
- **DDR 关系**：无直接依赖。
- **Verification 关系**：无直接依赖。
- **AI 关系**：无直接依赖。
- **NoC 关系**：无直接依赖。
- **Security 关系**：内存空间安全（`mss`）, 时间内存安全（`mts`）, 控制流完整性（`cfi`）, 代码指针完整性（`cpi`）和访问控制（`acc`）。

## 4. 公开链接

- **项目主仓库**：https://github.com/comparch-security/cpu-sec-bench
- **NEMU 执行环境**：XiangShanLab 仓库的 `external-contribution-project/memory-safety/` 目录，提供运行脚本 `run_cpu_sec_bench_nemu.sh` 与 `venue/` 执行脚本；其构建流程移植自 [cpu-sec-test-env](https://github.com/comparch-security/cpu-sec-test-env) 的 riscv64-nemu 执行环境，两者保持同源（本页核验与源环境 2026-12-10 四条件实测结果逐记录一致：内核 7.3.8, cpu-sec-bench `21aaef4`）。使用本项目不需要克隆该仓库。
- **NEMU（香山指令模拟器）**：https://github.com/OpenXiangShan/NEMU
- **Issue / 讨论区**：cpu-sec-bench 仓库的 GitHub Issues
- **论文, 报告或演示材料**：
  - Ciyan Ouyang, Da Xie, Hao Ma, Wei Song, Jiameng Ying, Sihao Shen, and Peng Liu. _MSTest: A property-oriented, comprehensive, and cross-platform test suite of memory safety_. IEEE Transactions on Dependable and Secure Computing, vol. 23, no. 2, pp. 2371–2386, March 2026.
  - Wei Song et al. _A comprehensive and cross-platform test suite for memory security_. [arXiv:2111.14072](https://arxiv.org/abs/2111.14072), November 2021.
  - 沈思豪, 解达, 宋威. 跨平台内存安全测试集设计. 计算机系统应用, 2022, 31(9): 39-49.
- **上游香山仓库或相关 PR**：无直接依赖

## 5. 在香山开发环境中的使用方法

### 环境要求

- 操作系统：Linux x86_64 宿主机，已在 Ubuntu 上验证。
- 软件依赖（一次性安装；本项目不使用 qemu）：

  ```bash
  sudo apt install build-essential gcc-13-riscv64-linux-gnu g++-13-riscv64-linux-gnu \
                   binutils-riscv64-linux-gnu device-tree-compiler cpio curl git python3 perl make \
                   libsdl2-dev
  ```

  `libsdl2-dev` 供 NEMU 编译使用（其 Makefile 在启用设备模拟时无条件链接 SDL2）。
- **GCC 16 riscv64 交叉工具链（所有条件都需要）**：客户机内核、三个 CFI 条件的测试程序以及 musl-CFI 工具链都用它编译。安装后以 `RISCV64_GNU_PREFIX=<工具链前缀>` 传入（例如 `/opt/riscv/bin/riscv64-unknown-linux-gnu-`；前缀为工具命令名的公共部分，以连字符结尾）。
- **musl 1.2.6 源码包（`zicfilp` 与 `both` 条件需要）**：这两个条件的测试程序链接静态 musl-CFI 工具链，首次运行会按 `venue/pins.sh` 固定的版本构建该工具链（约十分钟，一次构建后被两个 musl 条件共享复用）。构建所需的 musl 源码包用 `MUSL_TARBALL=<musl-1.2.6.tar.gz 路径>` 预置（按 sha256 校验后使用），或放入 `CPU_SEC_BENCH_SEED_DIR` 目录。两者都未提供时，从上游自动下载。
- 环境配置的完整说明参见本仓库课程《香山开发环境》（`xiangshan-course/docs/1-xiangshan-development-environment/`）第 1 章与第 4 章。
- 网络：首次运行需联网下载上游源码并编译客户机内核，约二十分钟；之后可离线运行，数分钟完成。`zicfilp`/`both` 条件的首次运行另含约十分钟的 musl-CFI 工具链构建。单步超时上限可用环境变量 `DEPLOY_TIMEOUT` 调整。若不想本地编译，可直接使用预编译镜像，见下文。
- 磁盘：工作目录（默认 `build/`，已加入 `.gitignore`）每个条件约 3–4 GB，另有 musl-CFI 工具链缓存约 1–2 GB（四个条件共享一份）。

### 获取代码

```bash
# 本项目（XiangShanLab 仓库的一部分）
git clone https://github.com/OpenXiangShan/XiangShanLab

# 测试基准（任意路径，脚本只读使用）
git clone https://github.com/comparch-security/cpu-sec-bench
```

本页始终假设 cpu-sec-bench 的 master 分支可用，不固定基准版本。每次运行会把所用基准 commit 记入结果目录（`versions.txt` 的 `bench-head` 行）；同一 commit 的重复运行应得到逐记录一致的结果，见下文"结果复现与一致性"。

### 准备 NEMU

两个解释器来自同一上游仓库的两次克隆（或同一份源码树复制成两份），各建一份 defconfig。

方式一（推荐，与《香山开发环境》课程一致）：若已按课程第 1 章克隆并部署了 xs-env，NEMU 源码已包含在 `xs-env/NEMU`，无需单独克隆。source xs-env 的 `env.sh` 之后，`NEMU_HOME` 环境变量指向该目录，运行脚本会自动使用它；此时只需编译系统模式解释器：

```bash
cd $NEMU_HOME
make riscv64-xs_defconfig && make -j$(nproc)
# 编译产物：build/riscv64-nemu-interpreter
```

方式二（未使用 xs-env 时）：单独克隆 NEMU 并编译：

```bash
git clone https://github.com/OpenXiangShan/NEMU
cd NEMU && make riscv64-xs_defconfig && make -j$(nproc)
# 编译产物：build/riscv64-nemu-interpreter
```

运行脚本按 `NEMU_BIN`，`NEMU_DIR`，`NEMU_HOME` 的顺序查找普通解释器，也可以用 `--nemu` 直接给出 NEMU 检出目录或解释器二进制的路径。

CFI 条件（`zicfiss`，`zicfilp`，`both`）需要第二个解释器：以 `riscv64-xs-cfi_defconfig` 配置构建的 CFI 解释器。该 defconfig 随上游 master 自带，所用检出需为 2026-12-08 之后的 master（此前版本不含该 defconfig）；把源码树再克隆（或复制）一份后构建：

```bash
git clone https://github.com/OpenXiangShan/NEMU NEMU-cfi
cd NEMU-cfi && make riscv64-xs-cfi_defconfig && make -j$(nproc)
# 编译产物：build/riscv64-nemu-interpreter（用 --nemu-cfi 或环境变量
# NEMU_CFI_BIN / NEMU_CFI_DIR 传入）
```

`none` 条件使用普通解释器，CFI 条件使用 CFI 解释器；两个解释器都不锁定版本，每次运行把所用 commit 与二进制 sha256 记入结果目录。

注意：不要使用 `riscv64-xs-novga_defconfig`。该配置用于生成检查点，没有 PLIC 和 RVV 支持，串口 MMIO 行为也与 Linux 负载机不匹配，无法启动本项目的客户机；请始终使用 `riscv64-xs_defconfig`（CFI 解释器用 `riscv64-xs-cfi_defconfig`）。

### 使用预编译镜像（可选）

镜像组装需要在本地交叉编译客户机内核，是首次运行的主要耗时。如果不希望本地编译，可以加 `--prebuilt` 使用预先发布的镜像：运行脚本会跳过测试程序编译和镜像组装两个步骤，下载校验镜像后直接启动测试，无需安装交叉工具链，数分钟得到首次结果。与本页核验快照配套的四条件镜像随本次更新一并发布于 cpu-sec-test-env 仓库（releases 标签 `xiangshan-nemu-cfi`，测试集构建自 `21aaef4`），每个条件一个镜像文件并附带出处文件：

```bash
# 以 both 条件为例；zicfiss / zicfilp / none 换用 --features 取值
./run_cpu_sec_bench_nemu.sh --features both --bench /path/to/cpu-sec-bench --nemu-cfi /path/to/NEMU-cfi --prebuilt
```

`--prebuilt` 默认取 cpu-sec-test-env 仓库 `xiangshan-nemu-cfi` release 中当前条件的镜像与配套注册表；换标签用 `CPU_SEC_BENCH_RELEASE_TAG`，镜像与注册表地址也可分别用 `CPU_SEC_BENCH_IMAGE_URL` 与 `CPU_SEC_BENCH_REGISTRY_URL` 显式覆盖。脚本会自动下载同目录下的 `.sha256` 文件校验下载内容，也可以用 `CPU_SEC_BENCH_IMAGE_SHA256` 与 `CPU_SEC_BENCH_REGISTRY_SHA256` 直接指定校验值，校验不符时拒绝执行、不发布任何结果。每个镜像文件还附带 `.meta.json` 出处文件，声明该镜像的特性集、构建方式（libc 与编译选项的组合）、设备树声明与所用基准 commit；部署阶段会核对出处与 `--features` 选择一致，错配的镜像在启动前拒绝。校验通过后先完成部署（`--deploy-only` 在此结束，不启动），随后 `--run-only` 启动测试并汇总结果；省略模式参数则一次完成部署与启动。

镜像内打包了测试集，与基准版本一一对应。预编译镜像适用于快速试用，以及复现其发布时所基于的那个 commit；以当前 master 做正式运行时，请使用本地构建路径（不加 `--prebuilt` 且不设置镜像地址变量即可）。使用其他版本的 cpu-sec-bench 时应配套发布对应的镜像。设置 `CPU_SEC_BENCH_IMAGE_BENCH_COMMIT` 后，脚本会将其与 `--bench` 检出的 commit 比对，不一致时给出告警。

### 复用本机已有源码（可选）

上游源码仓与源码包在本机已存在时可以复用，避免重复下载：

- `WORKLOAD_BUILDER_LOCAL`, `OPENSBI_LOCAL`, `LIB_CHECKPOINT_ALPHA_LOCAL`：指向本机已有的对应 git 检出。脚本将其克隆到工作目录内并检出所需 commit，已有检出本身不会被修改，缺少所需 commit 时再从上游拉取。
- `CPU_SEC_BENCH_SEED_DIR`：指向一个存放内核, busybox 与 musl 源码包（`linux-7.3.8.tar.xz`，`busybox-1.36.1.tar.bz2`，`musl-1.2.6.tar.gz`）的目录，使用前脚本按 sha256 校验，不匹配的文件不会被使用。
- `MUSL_TARBALL`：直接指定 musl 1.2.6 源码包路径（优先于 `CPU_SEC_BENCH_SEED_DIR` 目录，校验失败即报错，不会静默改为联网下载）。

全部设置后，部署阶段无需外网。

### 构建, 运行和验证

```bash
cd XiangShanLab/external-contribution-project/memory-safety

# 完整流程（基线条件）：测试程序交叉编译, 客户机镜像组装, NEMU 执行, 结果汇总
./run_cpu_sec_bench_nemu.sh --bench /path/to/cpu-sec-bench --nemu /path/to/NEMU
# 已 source xs-env 的 env.sh 时，--nemu 可省略（脚本经 NEMU_HOME 自动定位）；
# --nemu 也可以直接给出解释器二进制路径，或通过环境变量 CPU_SEC_BENCH, 
# NEMU_BIN（或 NEMU_DIR, NEMU_HOME）传入。

# CFI 条件：换 --features 取值并用 --nemu-cfi 给出 CFI 解释器
./run_cpu_sec_bench_nemu.sh --features zicfiss --bench /path/to/cpu-sec-bench --nemu-cfi /path/to/NEMU-cfi

# 镜像已存在时，只重新执行测试并汇总结果
./run_cpu_sec_bench_nemu.sh --bench /path/to/cpu-sec-bench --run-only

# 只汇总最近一次运行的结果
./run_cpu_sec_bench_nemu.sh --summary

# 清空工作目录（只清当前条件的树；其它条件树, 共享的 musl-CFI 工具链缓存
# 与已发布的结果不受影响）
./run_cpu_sec_bench_nemu.sh --clean
```

三个执行步骤也可以单独调用以便调试：`venue/stage-corpus.sh`（测试程序编译与校验），`venue/build-image.sh`（镜像组装）和 `venue/boot.sh`（NEMU 执行与结果提取），用法见各脚本头部的注释。

### 安全特性组合与对比

默认运行（`--features none`）测量 RISC-V ISA 层的内存安全基线：客户机设备树不声明任何控制流完整性扩展，测试程序由 gcc-13 以普通方式编译。在此基础上，`--features` 选择开启哪些 RISC-V ISA 安全扩展。每个条件是完整的平台配置，各条件拥有独立的工作树（`build/<条件>/`）、独立的结果目录与独立的运行锁：

| 条件 | 设备树声明 | 构建方式 | 保护的转移 | 所需解释器 |
| --- | --- | --- | --- | --- |
| `none`（默认） | 无 | 普通（gcc-13，动态 glibc） | — | 普通 NEMU（`--nemu`） |
| `zicfiss` | 仅 Zicfiss | CFI glibc 类（GCC 16，`-fcf-protection=full`，动态 glibc, PIE） | 返回地址（影子栈） | CFI NEMU（`--nemu-cfi`） |
| `zicfilp` | 仅 Zicfilp | musl LP 类（GCC 16，静态 musl 1.2.6，`-fcf-protection=branch`，非 PIE） | 间接跳转与调用的目标（landing pad） | CFI NEMU（`--nemu-cfi`） |
| `both` | Zicfiss + Zicfilp | musl 双 MOP 类（GCC 16，静态 musl 1.2.6，`-fcf-protection=full`） | 两者 | CFI NEMU（`--nemu-cfi`） |

```bash
# 一次跑完四个条件（共享内核构建与 musl-CFI 工具链缓存）并输出对比报告
./run_security_matrix.sh --bench /path/to/cpu-sec-bench \
                         --nemu /path/to/NEMU --nemu-cfi /path/to/NEMU-cfi
# 只对比已有结果
./run_security_matrix.sh --compare-only

# 对比已有结果（等价于矩阵脚本最后一步）
./compare_security_results.py --work build --baseline none \
                              --out build/security-comparison/report.md
```

机制说明（均已按 Linux 7.3.8 源码与实测验证）：

- 所有条件共用同一个客户机内核：`CONFIG_RISCV_USER_CFI` 始终开启，是否生效由设备树的 ISA 声明决定（`venue/dtc-cfi.sh` 在固件编译时把所选扩展写入客户机设备树，`zicfilp`/`both` 两个 musl 条件的设备树内存节点同时扩展到 1 GiB 以容纳全静态链接的测试程序）。这样各条件之间的差异只来自声明与测试程序的构建方式，对比不受内核二进制差异干扰。
- OpenSBI v1.9 按设备树声明 FWFT 特性；内核在启动时向 SBI 请求影子栈特性，未声明时内核自行关闭用户态 CFI 的返回地址保护。
- 影子栈（Zicfiss，保护函数返回地址）由内核平台级维护：声明 zicfiss 后，内核在每次用户态上下文切换时读写 `ssp` CSR。普通解释器没有该 CSR，遇声明 zicfiss 的条件会在启动时 panic，因此 CFI 条件必须使用 CFI 解释器。`zicfiss` 条件的测试程序保持动态链接 glibc：影子栈对返回地址的保护不要求 libc 自身插桩，动态 glibc 类与基线使用同一种 libc，使返回地址保护的度量不受链接形态干扰；测试程序二进制另在启动时通过 prctl 自锁影子栈状态。
- landing pad（Zicfilp，保护间接跳转与调用的目标）在内核中是严格按线程 opt-in 的：声明 zicfilp 只提供能力。对 landing pad 而言 libc 必须与测试程序一同插桩：LPE 一旦在进程上启用，未插桩 libc 的第一次间接调用就会触发违规（早期设计实测过这条死因）。因此 `zicfilp` 与 `both` 条件的测试程序链接静态 musl-CFI 工具链：musl libc 与 libstdc++ 按 `-fcf-protection=branch` 构建，crtbegin/crtend 对象集与 libgcc 归档同样按类标记（`venue/stage-musl-cfi.sh` 构建并在每次部署时校验对象首指令与构建指纹哨兵（记于 versions.txt 的 musl-cfi-pinset 行），因为未标记的 crt 对象会在进程退出路径触发误捕获，这是本执行环境与源环境共同防住的一类混链缺陷）。`zicfilp` 条件的测试程序只锁 landing pad（其平台不声明 zicfiss，二进制不含需要 zimop 的影子栈指令）；`both` 条件的测试程序编译两种 MOP 集，启动时先锁影子栈，再经实测的 `PR_SET_CFI` 接口锁 landing pad。
- 测试程序自身的锁定通过启动时的 prctl 链完成（`zicfiss` 锁影子栈；`zicfilp` 锁 landing pad；`both` 先后锁两者），平台声明是 prctl 生效的前提。
- 结果的类一致性由两项检查保障：本地构建的镜像在部署阶段过构建身份校验（静态/动态形态、ISA 标签与 lpad/sspush 统计，错类混链在部署时即时失败）；预编译镜像在部署阶段做出处断言（`.meta.json` 出处与 `--features` 核对，错配拒绝）。启动检查（记录数与注册表一致，客户机 exit 0，`HIT GOOD TRAP`）是完整性检查，不承担类一致性判定。

四条件对比（核验快照，见下文"预期输出"）：

| 条件 | 攻击成功 (0) | 影子栈捕获 (30) | landing pad 捕获 (31) | 其余声明结果码 |
| --- | --- | --- | --- | --- |
| `none`（默认） | 230 | 0 | 0 | 16×13, 1×5, 262×3 |
| `zicfiss` | 215 | **15** | 0 | 16×9, 1×7, 2×2, 262×3 |
| `zicfilp` | 220 | 0 | **2** | 16×16, 1×7, 2×2, 267×4 |
| `both` | **207** | **15** | **2** | 16×12, 1×9, 2×2, 267×4 |

四个条件共有 32 个测试用例的结果不同，下面按原因分组说明；全部用例的逐个对照见对比报告附录。
1. 251 个测试用例中，219 个在四个条件下结果相同。acc、mss、mts 三类攻击按设计仍然成功：它们不劫持控制流，ISA 层的 CFI 不覆盖这类攻击，防御相关的差异集中在其余 32 个用例上。
2. CFI 捕获 17 个测试用例。影子栈捕获 15 个：12 个是返回地址劫持，3 个由 C++ 异常展开引发。异常展开走快路径，跳过中间帧的收尾代码，这些帧压入影子栈的返回地址不会被弹出，影子栈中保存的返回地址与实际不一致，下一次带校验的返回因此触发违规。landing pad 捕获 2 个，来自可执行页 gadget 对：全测试集中只有这两个用例的目标位于真正可执行的内存页（先 mmap 写入，再改为可执行，随后间接跳转）。未启用 landing pad 时跳转成功。启用后，目标的第一条指令不是 lpad，跳转被拒绝。两类捕获互不重叠，每种捕获码只出现在启用它的条件上。
3. 构建方式差异 12 个用例，来自 glibc 与静态 musl 两种用户态的差异，与 CFI 无关：分配器 4 个（ptmalloc 与 mallocng 的检测路径不同）、静态链接 2 个（不存在 GOT，攻击无法定位目标）、.rodata 可执行性 3 个（glibc 将其折叠进可执行段，musl 保持在只读页）、固定偏移假设 2 个（glibc 的堆布局满足偏移，musl 的不满足）、ASLR 表现 1 个（PIE 与非 PIE）。
4. 插桩编译的连带影响 2 个用例：CFI 条件的插桩编译使少数与 CFI 无关的指令生成了不同的机器码，个别用例的结果因此不同。
5. 已知残留 1 个用例：其结果依赖堆上残留状态，0 和 1 两种结果都已声明（源环境已裁定）。
6. 没有自锁失败：四个条件都没有出现 code 20，测试程序在所有条件下完成了自锁。zicfilp 单独声明时的静态 musl 用例测得 2 个 landing pad 捕获（code 31，即上文第 2 点的 gadget 对），landing pad 单独启用时的强制效果同样可测。
7. 两个执行环境结果一致：同一版本下，NEMU 与 qemu riscv64 的四条件结果逐个用例相同，测得的行为与具体解释器实现无关。

### 预期输出

- 每次运行的结果写入 `<work>/<条件>/results/<UTC 时间戳>/`（默认工作目录 `build/`），包含 `results.json`（逐条测试的结果码），`results.dat`，`variables.json`，`boot.log`（完整的客户机控制台输出），`meta.json`（运行元数据：基准 commit，特性集与构建方式，设备树声明，NEMU 与镜像的 sha256，记录数，客户机退出码）和 `versions.txt`（运行环境信息，含特性集，设备树声明，构建方式与上游版本行）。脚本最后输出分类统计。完整的运行要求记录数与基准注册表条数一致，且客户机以 exit 0 结束，NEMU 报告 `HIT GOOD TRAP`；执行超时的运行不写入任何结果。
- 矩阵运行的对比报告写入 `build/security-comparison/report-<UTC>.md`（同时打印到终端）：各条件的结果码直方图、各类别攻击成功数、相对基线转为被阻断的记录清单、`both` 相对 `zicfiss` 的 landing pad 增量，以及全部记录的逐条对照附录。

- **核验快照（2026-12-10，cpu-sec-bench `21aaef4`，NEMU `bec5a55198`，内核 7.3.8，musl 1.2.6）**：四个条件全部执行完毕，各 251 条记录，客户机 exit 0，NEMU 报告 `HIT GOOD TRAP`，零自锁失败（无 code 20）。各条件分布见表（上文"安全特性组合与对比"）；条件间恰 32 个用例结果不同、219 个用例结果相同，成因分组见上文。本次运行的对比报告：`build/security-comparison/report-20261210T175006Z.md`；四个条件的结果目录：`build/none/results/20261210T163518Z`，`build/zicfiss/results/20261210T164149Z`，`build/zicfilp/results/20261210T174406Z`，`build/both/results/20261210T175006Z`。与源环境（cpu-sec-test-env）同日四条件实测结果的逐记录对比为零差异。
- **测试报告**：结果目录即为测试报告，`boot.log` 保存完整的控制台输出。
- **已知限制**：
  1. NEMU 为功能级 ISA 模拟器，不包含微体系防御机制；本基线测量的是 ISA 层安全扩展的阻断能力，不能用于评估处理器的微体系硬件安全特性。
  2. 测试用例是蓄意构造的攻击程序。本执行环境中所有指令都在 NEMU 内解释执行，不会以宿主机进程的形式运行；宿主机上需要信任的只有 NEMU 二进制和 `build/` 目录下的镜像文件。
  3. 首次运行需要访问外部网络并下载固定版本的上游源码（或使用预编译镜像跳过本地编译）。上游版本变化时需同步更新 `venue/pins.sh`。
  4. cpu-sec-bench 与 NEMU 不锁定版本。基准或 NEMU 更新后，测试结果可能与本页的快照不同；每次运行都会记录所用版本，结果可追溯。
  5. 首次运行的主要耗时在客户机内核编译，`zicfilp`/`both` 条件的首次运行另有 musl-CFI 工具链构建。性能较弱的机器上，单步编译可能超过 `DEPLOY_TIMEOUT` 的默认上限（7200 秒），可按需调大。
  6. CFI 条件与基线的构建方式各不相同，解读时按条件区分：`zicfiss` 为 GCC 16 动态 glibc 类（`-fcf-protection=full`，PIE）；`zicfilp` 与 `both` 为静态 musl 类（`-fcf-protection=branch` / `=full`，非 PIE）。个别记录的结果码变化可能来自构建方式而非 CFI 拦截（对比报告对此按构建方式单独解释），解读时应以攻击成功与否的转变和 CFI 捕获码为准。

### 结果复现与一致性

测试结果由五个版本共同决定：cpu-sec-bench 的 commit、执行包的上游源码版本（`venue/pins.sh`）、NEMU 的版本、交叉工具链版本和 musl-CFI 工具链缓存（其构建指纹记入每个 musl 条件的 `versions.txt`）。每次运行都完整记录（`versions.txt` 的 `bench-head`，`nemu-commit`，`nemu-sha256`，`corpus-compiler` 各行与按条件出现的 `cfi-extensions`、`kernel-sha256`、`musl-cfi-pinset` 行，以及 `meta.json` 的镜像 sha256、`musl_cfi_pinset`、`kernel_image_sha256`）。

- 日常使用直接基于基准的 master 分支。基准演进而结果变化属正常现象：先用 `--summary` 与结果目录中的 `bench-head` 比对 commit，再判断差异来源。
- 同一 commit、同一组上游版本与同一工具链的重跑，应得到逐记录一致的结果。本次核验期间，全新工作树对 `both` 条件的重跑得到逐记录一致的结果与逐字节一致的镜像（镜像字节可复现，依赖 musl-CFI 工具链缓存的确定性构建，其调试路径映射使产物不随工作根位置漂移，构建指纹哨兵随工具链脚本变化自动失效重建）。本地缓存的工具链由本仓库脚本构建，其构建指纹哨兵值为 `8241db0340549435`，与源环境缓存的 `50f82441eee2dd14` 有意不同：工具链的字节不追求跨环境逐位一致，测试集与镜像的结果逐记录一致。glibc 类路径的镜像字节可复现性由同一组装机制的早期记录佐证。
- 需要精确复现本页快照时，检出 `21aaef4` 后重跑，用 `--summary` 与对比报告核对即可。

## 6. 组织, 实验室和贡献者

- **项目发起组织**：北京科技大学计算机与通信学院
- **具体实验室/团队**：网络空间安全系处理器体系结构安全研究小组
- **项目负责人**：宋威，北京科技大学计算机与通信工程学院教授（https://wsong83.github.io/）
- **项目负责人 GitHub 账号**：wsong83
- **项目负责人邮箱**：wsong83@gmail.com, wsong83@ustb.edu.cn
- **香山对接人**：袁苗苗
- **贡献者**：

| 贡献者 | GitHub 账号 | 邮箱 | 组织/实验室 | 贡献内容 | 公开主页 |
| --- | --- | --- | --- | --- | --- |
| 宋威 | wsong83 | wsong83@gmail.com | 北京科技大学计算机与通信工程学院| 项目管理，机制设计，测例设计与维护 | https://wsong83.github.io/ |
| 欧阳慈俨 | zintown | Ciyan_UCAS@outlook.com | 中国科学院信息工程研究所| 测例设计与维护 | https://github.com/zintown |
| 解达 | xxie-xd | xieda@iie.ac.cn | 中国科学院信息工程研究所 | RISC-V测例设计 | https://github.com/xxie-xd |
| 杨杼鑫 | doyo2024 | yangzhuxin21@mails.ucas.ac.cn | 中国科学院大学网络空间安全学院 | 测试与维护 | https://github.com/doyo2024 |
| 应佳蒙 |  |  | 中国科学院信息工程研究所 | 初始测试集设计 |  |
| 李博雅 | Liboya-CB |  | 中国科学院信息工程研究所 | 初始测试集设计 | https://liboya-cb.github.io/ |
| 马浩 |  |  | 中国科学院信息工程研究所 | CVE覆盖与测例分类评估 |  |

## 7. 贡献方式

- **适合贡献的方向**：
  - 向 cpu-sec-bench 补充或移植攻击样例；
  - 将本执行环境扩展到香山 RTL / Difftest 场景，在 ISA 基线之上评估微体系防御；
  - 跨平台对比分析（x86_64 宿主机, qemu riscv64, NEMU, CHERI 平台）与结果解读；
  - 结果的可视化与报告工具。
- **应用负载分析内容**：不适用。
- **参与方式**：通过 cpu-sec-bench 仓库的 Issue/PR 提交；本目录的登记文档与执行脚本通过 XiangShanLab 仓库的 PR 提交。
- **Issue / 任务入口**：https://github.com/comparch-security/cpu-sec-bench/issues
- **提交前检查**：以 cpu-sec-bench 仓库自身的要求为准。
- **代码审查要求**：以 cpu-sec-bench 仓库自身的要求为准。
- **行为准则或安全披露入口**：不适用。

## 8. 版本和变更记录

| 日期 | 版本或 commit | 变更内容 | 维护者 |
| --- | --- | --- | --- |
| 2026-12-10 | 四条件对比 | 执行包与源环境再对齐：新增四个测试条件（`none`/`zicfiss`/`zicfilp`/`both`，RISC-V ISA CFI 扩展的组合）与对比报告，新增预编译四条件镜像；四条件端到端验证，与源环境同日实测逐记录一致 | 宋威 |
| 2026-11-09 | 初始登记 | 完成项目登记；新增 NEMU 执行脚本（`run_cpu_sec_bench_nemu.sh` 与 `venue/`，覆盖测试程序交叉编译，客户机镜像组装, NEMU 执行与结果提取），构建流程与上游源码版本移植自 cpu-sec-test-env 的 riscv64-nemu 执行环境，并在全新克隆的 cpu-sec-bench（`cbe3bf9`）与 NEMU（`ae1ec3cd`）上完成端到端验证 | 宋威 |
