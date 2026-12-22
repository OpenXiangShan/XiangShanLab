# 香山 RTL 场景分析｜【PR 与主题】

> 推荐参考 [香山课程 · CBO Zero 三场景分析](https://github.com/OpenXiangShan/XiangShanLab/blob/dff1767bdfbb60ac2fa7e02ffa38df668edd4b85/xiangshan-course/docs/5-xiangshan-scenarios-analysis/scenarios-analysis/cbo-zero/cbo-zero-scenario.md)。看[场景一的波形与源码对照](https://github.com/OpenXiangShan/XiangShanLab/blob/dff1767bdfbb60ac2fa7e02ffa38df668edd4b85/xiangshan-course/docs/5-xiangshan-scenarios-analysis/scenarios-analysis/cbo-zero/cbo-zero-scenario.md#L122-L142)和[三条执行路径的差异](https://github.com/OpenXiangShan/XiangShanLab/blob/dff1767bdfbb60ac2fa7e02ffa38df668edd4b85/xiangshan-course/docs/5-xiangshan-scenarios-analysis/scenarios-analysis/cbo-zero/cbo-zero-scenario.md#L229-L238)。
>
> 例如，课程中第 4449 拍的 `io_data_write_valid=1`、`wmask=0xff`、`data=0`，对应当时版本 [MainPipe.scala 的写端口逻辑](https://github.com/OpenXiangShan/XiangShan/blob/abd0f867a86b66a92d4fc5d3c6d62944725c747f/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala#L963-L978)。结合该实现的掩码含义，说明这一拍整行写零。此处仅示范写法。

**分析范围**　【PR 链接与评审提交、涉及的测试、场景及本人负责的部分】

**分析依据**　【香山源码版本及链接、对应波形来自哪次运行、影响场景的关键条件】

## 场景一｜【场景名称】

### 测试目的与触发条件

【对应哪个测试？测试开始时有哪些关键状态？什么条件使它进入这条执行路径？】

### 执行过程中的 RTL 代码与波形

【从测试开始到结束，按关键事件说明具体哪段代码起作用，波形里能看到什么，以及它如何影响下一环节。】

【此处放标注关键事件的波形截图、可访问的波形片段或逐拍信号表。可用图注或下表解释代码与波形的对应关系。】

| 关键事件 | 香山源码位置与判断条件 | 对应波形区间、信号及取值变化 | 说明了什么、如何影响后续执行 |
|---|---|---|---|
| 【】 | 【】 | 【】 | 【】 |

### 场景结果与影响

【结合代码和波形说明最终结果及对其他模块或指令的影响。没有波形证据的部分，单独注明源码推断和待验证项。】

## 其他场景与差异（如有）

【共用过程可引用前文。说明从哪里开始分歧、为什么走向不同路径、对最终结果有何影响。】
