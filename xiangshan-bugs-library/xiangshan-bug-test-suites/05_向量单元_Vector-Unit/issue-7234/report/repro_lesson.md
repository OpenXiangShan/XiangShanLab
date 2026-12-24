# #7234 复现经验

- 触发点必须是向量指令的非零元素：单条 mcontrol6 data address trigger（`action=0, match=EQ`）的 `tdata2` 设为 `target_buf+4`（e32 元素1）；trigger 在元素1 命中后 DUT 报告 `vstart=1`。
- Store 与 Load 是两条独立缺陷路径，需分别构造 `vse32.v`/`vle32.v` 程序并各自提供 difftest 与 no-diff 运行：
  - Store 看 `StoreQueue.toSbufferVecValid` 被异常标志压掉后，`Sbuffer` 以 `vecValid=0` 拒绝整个 16 字节请求；重执行 `VSplit` 只产生元素1–3 掩码（byte mask `0xfff0`），元素0永久未写。
  - Load 看 `LoadUnit` 在 `s1_exception` 后仍用被 kill 的 `s3_merged_data_frm_pipe` 驱动 `vecldout`，`VLMergeBuffer` 将垃圾合并进元素0；重执行虽读回正确数据，但写回 `vstart=0` 时元素0未恢复。
- 程序自检退出码可用 XSTrap `.4byte 0x0005006b`（rs1=a0）传播 a0，0=GOOD TRAP、非0=BAD TRAP；issue 原 `.4byte 0x0000006b` 恒传 trap code 0，会导致 bug 标签也打印 GOOD TRAP，需注意修正。
- 工具链版本变化会改变 PC 偏移；不要直接拿 issue 日志的 PC 当本包 PC，需按本包反汇编重新确认 `test_insn` 与 bug 标签地址。
- 波形分析需分别跟踪 `StoreUnit_1` 与 `LoadUnit_1`，并注意重执行 `vecldout` 可能出现在另一个 LoadUnit（本包为 `LoadUnit_2`）；VCD 中不存在 `io_vecldout_ready` 时不能据此推断写回反压。
- 完整 VCD 约 1.7 GB/run；先确认报告与清理条件，再用 `purge_full_waves.py --require-run-report --verify-sha256` 清理并保留元数据。
