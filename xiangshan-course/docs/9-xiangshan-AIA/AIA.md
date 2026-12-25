# RISC-V 高级中断架构（AIA）

你正在写一个算矩阵乘法的程序。算到一半，串口收到字符 `A`。你翻遍了乘法代码，没找到一条读串口的指令。那 CPU 是怎么取走 `A`，又怎么接着算下去的？

沿着这个字符走一遍，就能看懂 RISC-V 高级中断架构（Advanced Interrupt Architecture，AIA）里几个部件各自做了什么。读图时，试着用手指沿着箭头往下走：请求到了哪里？谁把它记下来了？做完哪一步，这条记录才会消失？到了最后一章，我们再把串口交给一台暂停运行的虚拟机，看看这时谁替它记着请求。

## 课程目录

每次读一个小节。遇到时序图，先遮住下一行，猜猜哪个寄存器会变，再往下看。练习题的答案可以展开，留到自己算完再核对。

| 章 | 讲义 | 学完后应能独立解决的问题 |
| --- | --- | --- |
| 01 | [从中断到 MSI](AIA-01-Foundations.md) | 轮询能否满足时限？hart 何时会陷入？PLIC 如何避免重复领取？为什么一次写能表示中断？ |
| 02 | [AIA 架构与控制器](AIA-02-Architecture.md) | 画出有线与消息中断路径，推演 IMSIC 的候选选择，解释 APLIC 如何处理持续电平。 |
| 03 | [CSR 与中断仲裁](AIA-03-Control.md) | 用一条指令领取正确的身份，判断多个中断并存时谁先被处理。 |
| 04 | [中断路径与多核通信](AIA-04-Routing.md) | 从 UART、网卡和另一颗 hart 出发，算出写地址、数据及最终的中断原因码。 |
| 05 | [中断虚拟化与 MSI 重映射](AIA-05-Virtualization.md) | 解释暂停的 vCPU 如何保留请求，手算 IOMMU 转换，排查迁移时丢失的中断。 |

## 知识地图

箭头指向需要用到这项知识的小节。复习时可以反着走。比如读到 5.2，想不起来来宾怎样领取中断，就回到 3.1 看领取指令，再到 2.2 看中断文件怎样选出待领取的请求。

```mermaid
flowchart TD
    A[1.1 中断的本质] --> B[1.2 RISC-V 基础中断机制] --> C[1.3 PLIC] --> D[1.4 为什么需要 AIA]
    D --> E[1.5 MSI] --> F[2.1 AIA 总体架构]
    F --> G[2.2 IMSIC] --> I[3.1 CSR 访问] --> J[3.2 优先级与仲裁]
    F --> H[2.3 APLIC]
    H --> K[4.1 端到端中断路径]
    J --> K --> L[4.2 多核与 IPI]
    B --> M[5.1 中断虚拟化基础]
    G --> M --> N[5.2 来宾中断递交]
    I --> N
    J --> N
    L --> N --> O[5.3 IOMMU 与 MSI 重映射]
```

## 贯穿案例：一条请求的三个编号

串口明明只发了一次请求，为什么图里有 5、17、9 三个编号？读完第 2 章后，试着分别站在 APLIC、IMSIC 和 hart 的角度解释它们。

```text
UART 拉高输入线 5 ──▶ APLIC 把源 5 转成 MSI ──▶ hart 2 的 S 文件置位 17
                                                │
                                      递交与陷入条件满足
                                                ▼
                           软件领取身份 17 ◀── S 态外部中断，原因码 9
```

先关掉中断文件的递交开关，软件还能从文件里读到哪个编号？再把系统换成 APLIC 直接递交，图中哪一步就用不上了？可以回看 [IMSIC 选择规则](AIA-02-Architecture.md#part-2-2) 和 [三条完整路径](AIA-04-Routing.md)。

讲义里的设备编号、地址、时延和寄存器初值都是为算例选的。换到实际平台时，先核对例子用到的特权级和可选功能，再查平台的复位状态和地址布局。

## 官方规范

正文按下列版本的官方 PDF 标注章节号。在线 HTML 有时把引言单列，编号会错开。遇到这种情况，按章节标题查找。

| 资料 | 对照内容 |
| --- | --- |
| [RISC-V Advanced Interrupt Architecture 1.0，修订于 2025-03-12](https://docs.riscv.org/reference/aia/v1.0/index.html) | 第 1～2 章组件与 CSR，第 3～4 章 IMSIC 和 APLIC，第 5～6 章各级仲裁与虚拟化，第 7～8 章 IPI 和 MSI 转换 |
| [非特权架构 20260120](https://docs.riscv.org/reference/isa/v20260120/unpriv/intro.html#trap-defn) · [特权架构 20260120](https://docs.riscv.org/reference/isa/v20260120/priv/machine.html) | 中断、异常、陷入与特权级 |
| [RISC-V PLIC Specification 1.0.0](https://docs.riscv.org/reference/plic/v1.0.0/index.html) | 网关、通知、领取与完成 |
| [RISC-V IOMMU Architecture Specification 20260222](https://docs.riscv.org/reference/iommu/v20260222/index.html) | 设备上下文、MSI 地址识别与转换 |
