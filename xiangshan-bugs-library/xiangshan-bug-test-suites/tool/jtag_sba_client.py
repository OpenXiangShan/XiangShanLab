#!/usr/bin/env python3
"""主机侧 JTAG/DMI System Bus Access (SBA) 检查工具。

emu 用 `--enable-jtag --remote-jtag-port <port>` 启动后，本工具通过
DM 的 SBA 寄存器（sbcs=0x38、sbaddress0/1=0x39/0x3a、sbdata0/1=0x3c/0x3d）
直接发起 64 位系统总线读写，用来观察 DM SBA 在 TileLink 响应被拒绝
（denied）时的行为：

  - 合法地址（默认 0x80000000，DRAM 镜像起始处）：读/写都应成功，
    sberror=0，且 sbautoincrement=1 时 sbaddress 增加访问宽度；
  - 期望出错的地址（默认 0x00001000，落在 SoC 的 TLError 区间
    0x0-0x7fffffff）：sberror 应为 7(Other)，随后读回的 sbaddress 反映
    bug 版是否错误地自增、以及是否发完了整个访问的所有 beat。

用法: tools/jtag_sba_client.py <port>
环境变量: SBA_ACCESS(默认 3=64bit) SBA_VALID_ADDR SBA_ERR_ADDR
          SBA_VALID_WRITE_ADDR(默认 0x80100000) SBA_KEEPALIVE_S(默认 120)

流程结束后（halt -> program buffer 写 mscratch=0x1234 -> resume），配套
测试程序打印 SBA_DONE 并 halt，emu 自行退出；客户端保持连接空转直到
socket 关闭。注意：不能主动 close（remote_bitbang 在 EOF 时会忙等）。
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jtag_dmi_client import DTM, DM, log, EBREAK  # noqa: E402

DM_SBCS = 0x38
DM_SBADDR0 = 0x39
DM_SBADDR1 = 0x3a
DM_SBDATA0 = 0x3c
DM_SBDATA1 = 0x3d

SBERR = {0: 'none', 1: 'timeout', 2: 'badaddr', 3: 'align', 4: 'badaccess',
         7: 'other'}

# program buffer: t0 = 0x1234; mscratch = t0; ebreak
PROG_WRITE_MSCRATCH = [
    0x000012b7,   # lui   t0, 0x1
    0x23428293,   # addi  t0, t0, 0x234
    0x34029073,   # csrw  mscratch, t0
    EBREAK,
]


def sbcs_value(access, autoinc, readonaddr, clear_err=True):
    v = ((access & 7) << 17) | ((1 << 20) if readonaddr else 0)
    if autoinc:
        v |= 1 << 16
    if clear_err:
        v |= (7 << 12) | (1 << 22)      # sberror / sbbusyerror W1C
    return v


def sbcs_err(v):
    return (v >> 12) & 7


def show_sbcs(tag, v):
    log('%s sbcs=0x%08x version=%d sbasize=%d access=%d autoinc=%d '
        'readonaddr=%d busy=%d busyerror=%d error=%d(%s)'
        % (tag, v, (v >> 29) & 7, (v >> 5) & 0x7f, (v >> 17) & 7,
           (v >> 16) & 1, (v >> 20) & 1, (v >> 21) & 1, (v >> 22) & 1,
           sbcs_err(v), SBERR.get(sbcs_err(v), '?')))


def poll_idle(dtm, timeout=60.0, what='access'):
    t0 = time.time()
    v = dtm.read(DM_SBCS)
    while (v >> 21) & 1:                    # sbbusy
        if time.time() - t0 > timeout:
            raise RuntimeError('SBA never went idle (%s)' % what)
        time.sleep(0.02)
        v = dtm.read(DM_SBCS)
    return v


def read_addr(dtm):
    hi = dtm.read(DM_SBADDR1)
    lo = dtm.read(DM_SBADDR0)
    return (hi << 32) | lo


def read_data(dtm):
    lo = dtm.read(DM_SBDATA0)
    hi = dtm.read(DM_SBDATA1)
    return (hi << 32) | lo


def sba_read(dtm, addr, access=3, autoinc=True):
    dtm.write(DM_SBCS, sbcs_value(access, autoinc, True))
    dtm.write(DM_SBADDR1, (addr >> 32) & 0xffffffff)
    dtm.write(DM_SBADDR0, addr & 0xffffffff)        # triggers the read
    v = poll_idle(dtm, what='read@0x%x' % addr)
    return v, read_addr(dtm), read_data(dtm)


def sba_write(dtm, addr, data, access=2, autoinc=True):
    dtm.write(DM_SBCS, sbcs_value(access, autoinc, False))
    dtm.write(DM_SBADDR1, (addr >> 32) & 0xffffffff)
    dtm.write(DM_SBADDR0, addr & 0xffffffff)        # no trigger (readonaddr=0)
    if access == 3:
        dtm.write(DM_SBDATA1, (data >> 32) & 0xffffffff)
    dtm.write(DM_SBDATA0, data & 0xffffffff)        # triggers the write
    v = poll_idle(dtm, what='write@0x%x' % addr)
    return v, read_addr(dtm)


def halt_hart(dm, timeout=30.0):
    dm.d.write(0x10, 0x80000001)             # haltreq | dmactive
    t0 = time.time()
    while time.time() - t0 < timeout:
        if (dm.status() >> 9) & 1:           # allhalted
            return True
        time.sleep(0.05)
    return False


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 23334
    access = int(os.environ.get('SBA_ACCESS', '3'))
    valid_addr = int(os.environ.get('SBA_VALID_ADDR', '0x80000000'), 0)
    err_addr = int(os.environ.get('SBA_ERR_ADDR', '0x1000'), 0)
    valid_wr_addr = int(os.environ.get('SBA_VALID_WRITE_ADDR', '0x80100000'), 0)
    keepalive_s = float(os.environ.get('SBA_KEEPALIVE_S', '120'))
    width = 1 << access

    dtm = DTM(port)
    log('[tap] TAP reset, IR=DMI, idle 8')
    dm = DM(dtm)
    dm.enable()
    dm.show_status('[dmi]')
    show_sbcs('[sba] initial', dtm.read(DM_SBCS))

    # 等 hart 跑起来（程序在 mscratch==0x1234 的死循环里），让核与 L2/L3
    # 完成上电初始化，之后再从 SBA 访问 DRAM。
    time.sleep(1.0)
    dm.show_status('[dmi] before sba')

    # 1) 合法地址读：期望 error=0，且 autoincrement 让 sbaddress += 8
    valid_rd = None
    for i in range(8):
        v, addr_after, data = sba_read(dtm, valid_addr, access=access)
        log('[sba] valid-read  try%d addr=0x%x err=%d addr_after=0x%x data=0x%016x'
            % (i, valid_addr, sbcs_err(v), addr_after, data))
        if sbcs_err(v) == 0 and addr_after == valid_addr + width:
            valid_rd = (v, addr_after, data)
            break
        time.sleep(1.0)

    # 2) 期望被 TLError 拒绝的地址读
    v, err_rd_addr_after, err_rd_data = sba_read(dtm, err_addr, access=access)
    log('[sba] err-read    addr=0x%x err=%d(%s) addr_after=0x%x data=0x%016x'
        % (err_addr, sbcs_err(v), SBERR.get(sbcs_err(v), '?'),
           err_rd_addr_after, err_rd_data))
    err_rd = (v, err_rd_addr_after, err_rd_data)

    # 3) 合法地址 32 位写 + 回读验证
    wr_data = 0x5a5aa5a5
    v, addr_after = sba_write(dtm, valid_wr_addr, wr_data, access=2)
    log('[sba] valid-write addr=0x%x data=0x%08x err=%d addr_after=0x%x'
        % (valid_wr_addr, wr_data, sbcs_err(v), addr_after))
    valid_wr = (v, addr_after)
    v, rb_addr_after, rb_data = sba_read(dtm, valid_wr_addr, access=2,
                                         autoinc=False)
    log('[sba] readback    addr=0x%x err=%d addr_after=0x%x data=0x%08x'
        % (valid_wr_addr, sbcs_err(v), rb_addr_after, rb_data & 0xffffffff))

    # 4) 期望被拒绝的 32 位写
    v, err_wr_addr_after = sba_write(dtm, err_addr, wr_data, access=2)
    log('[sba] err-write   addr=0x%x data=0x%08x err=%d(%s) addr_after=0x%x'
        % (err_addr, wr_data, sbcs_err(v), SBERR.get(sbcs_err(v), '?'),
           err_wr_addr_after))
    err_wr = (v, err_wr_addr_after)

    log('[sba] SUMMARY valid_read_err=%d valid_read_addr=0x%x '
        'err_read_err=%d err_read_addr=0x%x valid_write_err=%d '
        'valid_write_addr=0x%x err_write_err=%d err_write_addr=0x%x'
        % (sbcs_err(valid_rd[0]) if valid_rd else -1,
           valid_rd[1] if valid_rd else 0,
           sbcs_err(err_rd[0]), err_rd[1],
           sbcs_err(valid_wr[0]), valid_wr[1],
           sbcs_err(err_wr[0]), err_wr[1]))

    # 5) 收尾：halt -> mscratch=0x1234 -> resume，让程序打印 SBA_DONE 并 halt
    if not halt_hart(dm):
        log('[dmi] ERROR: haltreq did not reach allhalted')
        return 1
    dm.show_status('[dmi] after haltreq')
    dm.run_progbuf('WMS', PROG_WRITE_MSCRATCH)
    try:
        if not dm.resume():
            log('[dmi] ERROR: resumereq did not reach allresumeack')
            return 1
        dm.show_status('[dmi] after resumereq')
    except OSError as e:
        # 程序在 resume 后立刻 halt，emu 可能在 allresumeack 轮询期间就退出。
        log('[dmi] connection closed during resume (%s); emulator exited' % e)

    t0 = time.time()
    while time.time() - t0 < keepalive_s:
        try:
            dtm.idle(4)
        except (OSError, RuntimeError):
            log('[dmi] connection closed (emulator exited)')
            break
        time.sleep(0.1)
    log('[dmi] client done')
    dtm.t.close()
    return 0


if __name__ == '__main__':
    sys.exit(main())
