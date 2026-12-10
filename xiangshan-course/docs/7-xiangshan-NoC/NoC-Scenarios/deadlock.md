# CHI 死锁

## 1. 什么是死锁

死锁是指一组操作互相等待，谁也无法先推进。如果环外还有操作能独立释放足够的资源，等待仍可解除。队列满、信用耗尽或请求超时都只能说明传输或处理受阻。

## 2. CHI 死锁的场景

以下按引入等待的主要条件分为五类。实际的死锁可能同时涉及几类依赖。RN 表示请求节点，HN 表示归属节点。图中 **A → B** 表示「A 必须等 B 才能推进」。

### 2.1 事务资源

事务的完成依赖表项或缓冲。如果用于收尾的确认、响应或数据也需要从同一个池取得新资源，就可能等到自己要释放的资源。

**读完成确认。** RN 发出一笔要求完成确认的读。HN 已返回 `CompData`，但还有一项收尾工作：收到 `CompAck` 后才能回收跟踪该读的表项。RN 用 `CompData.DBID` 作为 `CompAck.TxnID`，使 HN 能找到原来的事务。

问题出在 HN 把新请求的表满检查也用在了完成确认上。当池里每个表项都只等各自的 `CompAck` 时，确认已经到达，处理逻辑仍要先等一个空表项。

```mermaid
flowchart LR
    A["HN 释放读表项"] -->|等确认| B["HN 处理 CompAck"]
    B -->|等空表项| A
```

`CompAck` 可以查找并更新原表项。这样即使新读仍因表满进不来，旧读也能完成并腾出位置。

### 2.2 通道、缓冲与链路流控

共享队列、通道门控和转发缓冲都会让消息互相等待。即使端点能独立接收各通道，互连内部的缓冲依赖也可能在多跳路径上闭合。

**Snoop 等请求发出。** HN 正在处理一笔一致性请求，需要探测另一个 RN 持有的缓存行。它发出 SNP 后保留请求表项，等该 RN 回 `SnpResp`，或在需要数据时回 `SnpRespData`。

该 RN 此时还想发出一笔新请求。若它规定出站 REQ 必须先通过才能处理入站 SNP，而 HN 的容量已满、反压又传回 RN，那么新请求就要等 HN 腾出表项。HN 腾出表项所需的 Snoop 响应，恰好被这笔新请求挡住。

```mermaid
flowchart LR
    A["HN 释放请求表项"] -->|等 Snoop 响应| B["RN 处理 SNP 并返回响应"]
    B -->|等新 REQ 发出| C["HN 接收 RN 的新 REQ"]
    C -->|等空表项| A
```

CHI 允许 RN 的 SNP 处理等待出站 RSP 或 DAT 推进，但不得等待出站 REQ。让 Snoop 在新请求受阻时仍能被处理，就切断了图中从 SNP 到 REQ 的依赖。

### 2.3 事务顺序与地址冲突

顺序规则决定哪些事务必须先完成，同地址保护决定哪些操作能同时进行。它们可能与表项和缓冲的分配顺序冲突。

**有序写。** RN0 按 A1、A2 的顺序发写，RN1 按 B1、B2 的顺序发写。A1、B2 发往 HN0，B1、A2 发往 HN1。本例使用 CHI E.b §2.8.5 的优化有序写（Streaming Ordered Writes），适用于 `WriteUnique` 和 `WriteNoSnp`。在互连不能重映射 `TgtID` 的前提下，请求方对不同目标连续发写时，可以在前一笔获得缓冲许可前发出后一笔。

设每个 HN 都只有一个可供这组写使用的表项。B2 先占了 HN0 的唯一表项，A2 先占了 HN1 的唯一表项。HN1 释放 A2 要等 A2 的 `CompAck`，RN0 要先收到 A1 的 `Comp` 才能发这个确认，而 A1 正在等 HN0 的空位。HN0 的 B2 也同样等 B1 完成，B1 又被 HN1 的 A2 占位挡住。

```mermaid
flowchart TB
    A["HN0 释放 B2 占用的唯一表项"] -->|B2 的 CompAck 等 B1 的 Comp| B["HN1 完成较早的写 B1"]
    B -->|B1 等 HN1 空槽| C["HN1 释放 A2 占用的唯一表项"]
    C -->|A2 的 CompAck 等 A1 的 Comp| D["HN0 完成较早的写 A1"]
    D -->|A1 等 HN0 空槽| A
```

此处每个 RN 等前写完成的要求都来自同一有序流，环却跨越两个 HN。规范给出的避免方法包括限制可同时使用该优化的请求方数量。在适用的写事务中，也可以借助 `WriteDataCancel` 解除相关依赖。

### 2.4 请求重试与协议信用

重试需要匹配的 P-Credit。信用发放、已获信用的请求能否发出，以及普通请求能否被接纳，都会影响重试路径的前进。

**队首请求堵住释放路径。** A 和 B 都已到达 HN 的接收队列。队首的 A 是允许重试的首次请求，排在它后面的 B 是带匹配 P-Credit 的重发请求。HN 只有一个可供两者使用的执行表项，这一项已预留给 B。

若 HN 必须给队首请求分配执行表项才让它出队，A 就会停在队首。B 有资格使用预留表项，却无法越过 A。A 等 B 用完并释放表项，B 等 A 让出队首。

```mermaid
flowchart LR
    A["A 从 HN 接收队列出队"] -->|等执行表项可分配给 A| B["B 用完并释放预留表项"]
    B -->|等 B 取得执行表项| C["HN 从队列取出 B"]
    C -->|等 A 让出队首| A
```

HN 已收到 A，可以在未给 A 分配执行表项时返回 `RetryAck`，结束这次尝试并让 A 出队。B 随后使用预留表项执行，A 则等到获得匹配的信用后再发。

### 2.5 多阶段事务与同步

分段消息和数据拉取要保留接纳后续消息的能力。同步操作要让它等待的操作继续推进。遇到不支持的操作时，也需要有合规的完成路径来释放事务资源。

**两段 DVM Snoop。** DVM 操作用于分发地址转换维护等操作。一笔 `SnpDVMOp` 由两段 SNP 消息组成，使用同一个 `TxnID`。两段可按任意顺序到达，RN 收到两段后才能完成相关处理并响应。

若 RN 只给重组路径留了一段的接收容量，先到的一段会占住这份容量等另一段，后到的一段却没有位置可进。发送方即使已有第二段可以发送，也无法完成传输。

```mermaid
flowchart LR
    A["RN 腾出 DVM 接收容量"] -->|等第二段到达| B["RN 收齐 SnpDVMOp 两段"]
    B -->|第二段等接收容量| A
```

CHI 要求发送前确认接收端已经为两段预留容量。规范还为 DVM Non-Sync 单独规定了跟踪容量方面的前进性要求。

## 3. 香山实例：CMO 写回与 Snoop 互等

### 3.1 现象：一笔写回进不了 OpenLLC 的主流水线

修复提交 `4d4cdf0d` 记录的现象是 `RequestBuffer leak`。OpenLLC 用 `RequestBuffer` 暂存已经收到、尚未进入主流水线的请求。主流水线接走请求时，`RequestBuffer.scala` 才会清除对应表项的 `valid`。如果这一项一直有效，计数器达到阈值就会触发 `ReqBuf Leak`。

因此，从告警只能知道**请求留在缓冲里太久**。提交说明进一步指向一笔 CMO 的写回。下文根据修复前的 RTL 还原等待关系，用 X 表示 CMO 写回的缓存行，用 Y 表示被它挡住的另一条缓存行。

### 3.2 修复前的 RTL：谁能先释放资源

**写回已经在 OpenLLC，为什么还要等？** CoupledL2 执行需要写回的缓存维护操作（CMO，例如 `cbo.flush`）时，将 X 的写回交给一个子事务（`sidecar`）。写回完成后，`replaceDone` 通知父事务继续。此时 X 虽然已进入 OpenLLC 的请求缓冲，但还要等入口仲裁器接走。

在修复前的 `8142c128` 中，`RequestArb.scala` 对非 refill 请求统一检查 Snoop 容量。它把已占用的 Snoop 表项和流水线中可能要分配的表项加在一起。达到上限就阻止请求通过入口，即使当前请求是一笔写回。关键代码如下。

```scala
val blockBySnp = !task_s1.bits.refillTask && (
  snoopAddrConflict ||
  Cat(snpInfo.map(e => e.valid && e.bits.reqID === reqID_s1)).orR ||
  (inflight_snoop +& potential_snoop) >= mshrs.snoop.U
)
val blockEntrance = blockByMainPipe || blockByRefill || blockByResp || blockBySnp || blockByMem
io.busTask_s1.ready := io.dirRead_s1.ready && !io.refillTask_s1.valid && !blockEntrance
```

`busTask_s1` 直接连到 `RequestBuffer` 的输出。入口的 `ready` 拉低后，缓冲中的写回就无法握手，对应表项也无法释放。

**Snoop 已经发了，为什么还占着表项？** OpenLLC 还要记住哪些目标 RN 没有响应，所以发出 Snoop 后不会立即回收跟踪表项。只有最后一个目标的响应收齐，`SnoopUnit.scala` 才清除该表项的 `valid`。这里的关键是，写回要等这些表项腾出，而表项能否腾出取决于 CoupledL2 能否处理 Snoop。

**Y 和 X 是不同的行，为什么也被挡住？** CoupledL2 的 `RXSNP` 先把收到的 Snoop 放进队列，再决定队首能否出队。旧代码扫描在途事务的状态，判断是否有 CMO 正在保护本地缓存状态：

```scala
val cmoBlockSnpMask = VecInit(io.refillInfo.map(s =>
  s.valid && s.bits.dirHit && isValid(s.bits.meta.state) &&
  !s.bits.s_cmoresp && (!s.bits.s_release || !s.bits.w_rprobeacklast || !s.bits.s_cmometaw) &&
  !s.bits.willFree
)).asUInt
val cmoBlockSnp = cmoBlockSnpMask.orR
```

这段代码只回答「有没有一个 CMO 仍需保护」。它没有检查队首 Snoop 访问哪一行。于是 X 命中条件时，`cmoBlockSnp` 就会经由 `stall` 把队列出队口的 `ready` 拉低，Y 即使早已入队，也无法交给后续逻辑产生响应。如果其余 Snoop 也无法独立释放足够容量，写回和 Snoop 就会一直互等。

```mermaid
flowchart LR
    A["CoupledL2 的 CMO X 继续"] -->|等子事务完成| B["X 的写回完成"]
    B -->|通过入口需要容量| C["OpenLLC 腾出 Snoop 容量"]
    C -->|等 Y 的响应| D["CoupledL2 响应 Snoop Y"]
    D -->|旧条件要求 CMO X 先推进| A
```

### 3.3 修复：只在同一行的数据确实有冲突时等待

保护条件要回答的是「Y 访问的行，是否就是 X 正在处理的行」。`4d4cdf0d` 在原状态检查后加上 `set/tag` 匹配：

```diff
-    !s.bits.willFree
+    !s.bits.willFree &&
+    s.bits.set === task.set && s.bits.reqTag === task.tag
```

Y 和 X 的地址不同，所以 X 的 CMO 不再挡住 Y。只要没有其他冲突，Y 就能出队并返回响应。若这是某个 Snoop 表项等待的最后一个响应，该表项就能释放。等 Snoop 表项的占用降到入口限制以下，X 的写回就可以进入主流水线。

对同址 Snoop，还要看**写回子事务手里是否已有可用的快照**。探测完成、`ReleaseBuf` 快照就绪，且写回没有进入写数据已交给主流水线的阶段时，子事务可以用快照处理 Snoop。补丁用 `sidecarNestSnpMask` 表示这个条件，并让它解除 CMO 的阻塞：

```diff
-val cmoBlockSnp = cmoBlockSnpMask.orR
+val cmoBlockSnp = cmoBlockSnpMask.orR && !sidecarNestSnpMask.orR
```

这里的入口依赖以 `8142c128` 为准。`a041f075` 的 `blockEntrance` 没有接入 `blockBySnp`，不能从该版本推出上述写回等待。

协议依据为 Arm IHI 0050E.b §2.8（顺序约束）、§2.11（请求重试）、§4.11（地址冲突）、§7.2–7.3（Cache Stashing）、§8.1.3（DVM 流控）、§13.4.1（通道依赖）、§14.2（链路信用）和 §16.1.1（DVM 支持属性）。
