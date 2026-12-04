#!/usr/bin/env python3
"""主机侧 JTAG/DMI 客户端（remote bitbang -> TAP -> DTM -> DM），PR #3472 定制。

用途：在没有 OpenOCD 的环境里用 DM program buffer 置 dcsr.EBREAKM
（dcsr 只有 Debug Mode 可写，裸机程序自己写不了），再 resume 让测试
程序继续跑；程序用 dcsr 本身做握手（有界轮询 EBREAKM 位），因此这里
不再需要往内存里写标志位。

流程：
  1. TAP reset -> IR=DMI -> dmactive -> haltreq
  2. --set-ebreakm：program buffer 执行
        csrr t0,dcsr ; lui t1,8 ; or t0,t0,t1 ; csrw dcsr,t0 ; ebreak
     （读-改-写，保留 dcsr.prv=3；直接写 0x8000 会把 prv 清成 U 模式，
       hart resume 后第一条 M 态 CSR 指令就非法，整个程序跑飞）
     再用 SNAP 读回 dcsr/dpc 做核对
  3. resumereq，随后持续向 remote bitbang 服务端灌 idle 字符（'0'，
     每字符推进仿真若干拍，driver 是 SimJTAG TICK_DELAY+1）
  4. 每灌 chunk 个字符读一次 dmstatus：
       - allhalted=1  -> hart 自己进了 Debug Mode（#3472 的缺陷表现），
                         用 SNAP 读 dcsr.cause/dpc 打印后退出；
       - 连接被 reset -> 程序 halt、emu 进程退出（正确行为），正常退出；
       - 预算耗尽      -> 退出码 2

注意（与 PR #3422 相同）：
  - 不能发 'Q'（会永久毒化服务端 quit 状态）；
  - 客户端退出时 socket 关闭，服务端会在 "No Command Received." 上忙等，
    仿真线程卡死，所以外层 runner 需要在客户端结束后把 emu 杀掉。
"""
import argparse
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from jtag_dmi_client import (  # noqa: E402
    DM, DTM, DM_DMCONTROL, DM_DMSTATUS, DM_DATA0, log,
)

# csrr t0,dcsr ; lui t1,8 ; or t0,t0,t1 ; csrw dcsr,t0 ; ebreak
SET_EBREAKM = [0x7b0022f3, 0x00008337, 0x0062e2b3, 0x7b029073, 0x00100073]
# lui t0,3 ; addi t0,t0,0x472 ; csrw mscratch,t0 ; csrr a0,mscratch ; ebreak
SET_MSCRATCH = [0x000032b7, 0x47228293, 0x34029073, 0x34002573, 0x00100073]
# csrr a0,dcsr ; csrr a1,dpc ; ebreak
SNAP = [0x7b002573, 0x7b1025f3, 0x00100073]

DCSR_CAUSE = {0: 'none', 1: 'ebreak', 2: 'trigger', 3: 'haltreq', 4: 'step'}


def snap(dm, tag):
    """读 dcsr/dpc 到 GPR 再经 abstract command 取回（CSR 不能直接读）。"""
    cmderr = dm.run_progbuf(tag, SNAP)
    dcsr = dm.read_gpr(10)
    dpc = dm.read_gpr(11)
    log('%s cmderr=%d dcsr=0x%016x (cause=%d/%s prv=%d ebreakm=%d) '
        'dpc=0x%016x'
        % (tag, cmderr, dcsr, (dcsr >> 6) & 7,
           DCSR_CAUSE.get((dcsr >> 6) & 7, '?'), dcsr & 3,
           (dcsr >> 15) & 1, dpc))
    return dcsr, dpc


def pump(dtm, dm, chunk, max_bytes):
    sent = 0
    while sent < max_bytes:
        try:
            dtm.t.r.send('0' * chunk)
        except OSError as e:
            log('[pump] emu exited (socket closed) after %d idle chars: %s'
                % (sent, e))
            return 0
        sent += chunk
        try:
            st = dm.status()
        except (OSError, RuntimeError) as e:
            log('[pump] emu exited during poll after %d idle chars: %s'
                % (sent, e))
            return 0
        if (st >> 9) & 1:          # allhalted
            log('[pump] HART RE-HALTED after resume (dmstatus=0x%08x)'
                % st)
            dm.show_status('[pump] halt')
            return 3
        if sent % (chunk * 8) == 0:
            log('[pump] %d idle chars, hart still running' % sent)
    log('[pump] timeout after %d idle chars without re-halt' % sent)
    return 2


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('port', type=int)
    ap.add_argument('--set-ebreakm', action='store_true')
    ap.add_argument('--chunk', type=int, default=512)
    ap.add_argument('--max-bytes', type=int, default=120000)
    args = ap.parse_args()

    dtm = DTM(args.port)
    log('[tap] TAP reset, IR=DMI, idle 8')
    dm = DM(dtm)
    dm.enable()
    log('[dmi] dmcontrol(after dmactive) = 0x%08x' % dtm.read(DM_DMCONTROL))
    dm.show_status('[dmi]')
    dm.show_abstractcs('[dmi]')

    if not dm.halt():
        log('[dmi] ERROR: haltreq did not reach allhalted')
        return 1
    dm.show_status('[dmi] after haltreq')
    snap(dm, '[dmi] at halt')

    if args.set_ebreakm:
        cmderr = dm.run_progbuf('SET_EBREAKM', SET_EBREAKM)
        log('[dmi] SET_EBREAKM cmderr=%d (读-改-写 dcsr.ebreakm=1，保留 prv)'
            % cmderr)
        snap(dm, '[dmi] after SET_EBREAKM')
        cmderr = dm.run_progbuf('SET_MSCRATCH', SET_MSCRATCH)
        log('[dmi] SET_MSCRATCH cmderr=%d mscratch 回读=0x%x (应为 0x3472)'
            % (cmderr, dm.read_gpr(10)))

    log('[dmi] chars before resume = %d' % dtm.nchars())
    if not dm.resume():
        log('[dmi] ERROR: resumereq did not reach allresumeack')
        return 1
    dm.show_status('[dmi] after resumereq')

    rc = pump(dtm, dm, args.chunk, args.max_bytes)
    if rc == 3:
        snap(dm, '[dmi] at re-halt')
    log('[dmi] client done, total chars = %d' % dtm.nchars())
    return 0 if rc in (0, 3) else rc


if __name__ == '__main__':
    sys.exit(main())
