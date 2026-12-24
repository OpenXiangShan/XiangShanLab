# #7233 复现经验

- 触发链需要先让 `lsq.io.exceptionAddr.vaddr` 留下一个陈旧的非零地址（锁定 TOR PMP 拒绝 M 态访问 `0x20000000` 即可稳定得到 cause 5），再构造 AMO 的 `tl_corrupt`。
- v2 L1D 的 AMO 命中路径不检查 `s3_data_error_wb`，必须让目标行 miss：先填充 4-way set 的 4 个脏行，再用同 set load 驱逐一个脏行，使 corrupt ReleaseData 在 L2 标记 dataErr；随后 AMO 该地址才能收到 corrupt GrantData。
- L1D 伪错误注入配置：CtrlUnit `0x38022010..0x38022048` 写全 1 mask，`0x38022000` 写 `0xff9`（bank=0xff、comp=1 data、ese=1），注入后尽快写 0 停止。
- v3 有地址哈希与 AMO `BlockBack`，且 `ExceptionInfoGen` 全无效时选 port 7（AtomicsUnit）导致整机 mtval 偶然正确；不要用 v3 整机结果否定 issue，v3 证据应看单元级 `io.exceptionInfo.valid`。
- v3 `TRAP` 指令 ALU 结果为 0，不能依赖 trap code 判定自检，需用 UART 输出或显式分支。
