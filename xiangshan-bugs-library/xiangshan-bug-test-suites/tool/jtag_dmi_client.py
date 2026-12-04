#!/usr/bin/env python3
"""主机侧 JTAG/DMI 调试客户端（remote bitbang -> TAP -> DTM -> DM）。

最初为 PR #3422（Debug Mode 中的 trap 不得改写 M 态 trap CSR）编写：
emu 用 `--enable-jtag --remote-jtag-port <port>` 起一个 remote bitbang 服务端，
本客户端连上去完成

  dmactive -> haltreq（停在测试程序 poll 循环里）
  -> 依次执行 program buffer 小程序（postexec）：
       P0  mscratch = 0x80080000（结果区地址）
       PA  mepc/mcause/mtval = 哨兵值，ebreak
       PB  抓拍 ebreak 之后的 CSR 到结果区 +0x40..，同时留在 s3/s4/s5
       PC  ecall（在 debug mode 中产生 cause=11 的 exception）
       PD  抓拍 ecall 之后的 CSR 到结果区 +0..，同时留在 s0/s1/s2
       PE  结果区 +0x18 = 1（done）
  -> 读 s0..s5（主机侧证据）-> resumereq

之后 hart 继续跑测试程序，从结果区打印 PASS/BUG 并 halt。

注意：
- 不能调用 remote_bitbang 的 'Q'（会永久毒化 quit 状态）；
- 客户端不能先关连接（EOF 会让服务端忙等 "No Command Received." 卡死仿真线程），
  所以 resume 之后要一直空转保持连接，直到 emu 自己退出。
- PROGBUF 只写实际用到的字：每个小程序都以 ebreak 自终止，短写可明显缩短 DMI
  往返时间。
"""
import socket
import sys
import time

IR_IDCODE = 0x01
IR_DMI = 0x11

OP_NONE, OP_READ, OP_WRITE = 0, 1, 2

DM_DATA0 = 0x04
DM_DATA1 = 0x05
DM_DMCONTROL = 0x10
DM_DMSTATUS = 0x11
DM_ABSTRACTCS = 0x16
DM_COMMAND = 0x17
DM_PROGBUF0 = 0x20

EBREAK = 0x00100073

P0 = [0x00001337, 0x0013031b, 0x01331313, 0x34031073, EBREAK]
PA = [0x101232b7, 0x4502829b, 0x34129073, 0x02b00293, 0x34229073,
      0x0afeb2b7, 0x1232829b, 0x34329073, EBREAK]
PB = [0x34002373, 0x341022f3, 0x04533023, 0x00028993,
      0x342022f3, 0x04533423, 0x00028a13,
      0x343022f3, 0x04533823, 0x00028a93, EBREAK]
PC = [0x00000073, EBREAK]
PD = [0x34002373, 0x341022f3, 0x00533023, 0x00028413,
      0x342022f3, 0x00533423, 0x00028493,
      0x343022f3, 0x00533823, 0x00028913, EBREAK]
PE = [0x34002373, 0x00100293, 0x00533c23, EBREAK]


def log(msg):
    print(msg, flush=True)


class RBB:
    def __init__(self, port):
        self.s = socket.create_connection(('127.0.0.1', port), timeout=30)
        self.s.settimeout(30)
        self.nchars = 0

    def send(self, text):
        self.s.sendall(text.encode())
        self.nchars += len(text)

    def recv(self, n):
        buf = b''
        while len(buf) < n:
            b = self.s.recv(n - len(buf))
            if not b:
                raise RuntimeError('connection closed')
            buf += b
        return buf


class TAP:
    def __init__(self, port):
        self.r = RBB(port)
        self.ir_sel = None

    @staticmethod
    def _cmd(tck, tms, tdi):
        return chr(0x30 | (tck << 2) | (tms << 1) | tdi)

    def pulse(self, tms, tdi=0, n=1):
        seq = ''.join(self._cmd(0, tms, tdi) + self._cmd(1, tms, tdi)
                      for _ in range(n))
        self.r.send(seq)

    def reset(self):
        self.pulse(1, 0, 6)   # 5+ 个 TMS=1 -> Test-Logic-Reset
        self.pulse(0)         # -> Run-Test/Idle
        self.ir_sel = None

    def shift(self, value, nbits):
        seq = []
        for i in range(nbits):
            tdi = (value >> i) & 1
            tms = 1 if i == nbits - 1 else 0
            seq.append(self._cmd(0, tms, tdi))
            seq.append('R')                      # 采样 TDO（下降沿后）
            seq.append(self._cmd(1, tms, tdi))
        self.r.send(''.join(seq))
        raw = self.r.recv(nbits).decode()
        out = 0
        for i, c in enumerate(raw):
            if c == '1':
                out |= (1 << i)
        return out

    def set_ir(self, ir):
        if self.ir_sel == ir:
            return
        self.pulse(1)          # Select-DR
        self.pulse(1)          # Select-IR
        self.pulse(0)          # Capture-IR
        self.pulse(0)          # Shift-IR
        self.shift(ir, 5)
        self.pulse(1)          # Exit1-IR
        self.pulse(0)          # Update-IR -> RTI
        self.ir_sel = ir

    def dr(self, value, nbits):
        self.pulse(1)          # Select-DR
        self.pulse(0)          # Capture-DR
        self.pulse(0)          # Shift-DR
        cap = self.shift(value, nbits)
        self.pulse(1)          # Exit1-DR
        self.pulse(0)          # Update-DR -> RTI
        return cap

    def close(self):
        try:
            self.r.s.close()
        except OSError:
            pass


class DTM:
    """DMI 事务：op(2) | data<<2 | addr<<34，41bit LSB-first。"""

    def __init__(self, port):
        self.t = TAP(port)
        self.t.reset()
        self.t.set_ir(IR_DMI)
        self.idle(8)

    def idle(self, n=8):
        self.t.pulse(0, 0, n)   # RTI 中保持 TMS=0，满足 dmiIdleCycles>=5

    def nchars(self):
        return self.t.r.nchars

    def scan(self, op, data, addr):
        req = (op & 3) | ((data & 0xffffffff) << 2) | ((addr & 0x7f) << 34)
        cap = self.t.dr(req, 41)
        self.idle(8)
        return cap

    @staticmethod
    def decode(cap):
        return cap & 3, (cap >> 2) & 0xffffffff, (cap >> 34) & 0x7f

    def xact(self, op, data, addr):
        self.scan(op, data, addr)
        last_resp = None
        for _ in range(200):
            cap = self.scan(OP_NONE, 0, 0)
            resp, rdata, raddr = self.decode(cap)
            if resp != 3:                     # 3 = busy，继续轮询
                return resp, rdata, raddr
            last_resp = resp
        raise RuntimeError('DMI stuck busy (last=%r)' % (last_resp,))

    def read(self, addr):
        for _ in range(8):
            resp, data, raddr = self.xact(OP_READ, 0, addr)
            if resp == 0:
                return data
            if resp != 2:
                raise RuntimeError('DMI read addr 0x%02x resp %d' % (addr, resp))
        raise RuntimeError('DMI read retries exhausted')

    def write(self, addr, data):
        for _ in range(8):
            resp, _, _ = self.xact(OP_WRITE, data, addr)
            if resp == 0:
                return
            if resp != 2:
                raise RuntimeError('DMI write addr 0x%02x resp %d' % (addr, resp))
        raise RuntimeError('DMI write retries exhausted')


class DM:
    def __init__(self, dtm):
        self.d = dtm

    def status(self):
        return self.d.read(DM_DMSTATUS)

    def show_status(self, tag):
        st = self.status()
        log('%s dmstatus=0x%08x version=%d anyhalted=%d allhalted=%d '
            'anyrunning=%d allrunning=%d allresumeack=%d'
            % (tag, st, st & 0xf, (st >> 8) & 1, (st >> 9) & 1,
               (st >> 10) & 1, (st >> 11) & 1, (st >> 17) & 1))
        return st

    def abstractcs(self):
        return self.d.read(DM_ABSTRACTCS)

    def show_abstractcs(self, tag):
        cs = self.abstractcs()
        log('%s abstractcs=0x%08x datacount=%d progbufsize=%d busy=%d cmderr=%d'
            % (tag, cs, cs & 0xf, (cs >> 24) & 0x1f, (cs >> 12) & 1,
               (cs >> 8) & 7))
        return cs

    def enable(self):
        self.d.write(DM_DMCONTROL, 0x1)

    def halt(self):
        self.d.write(DM_DMCONTROL, 0x80000001)      # haltreq | dmactive
        for _ in range(200):
            if (self.status() >> 9) & 1:
                return True
            time.sleep(0.02)
        return False

    def clear_cmderr(self):
        cs = self.abstractcs()
        if (cs >> 8) & 7:
            self.d.write(DM_ABSTRACTCS, 0x700)      # cmderr 是 W1C

    def write_progbuf(self, words):
        if len(words) > 16:
            raise ValueError('program too long: %d' % len(words))
        for i, w in enumerate(words):
            self.d.write(DM_PROGBUF0 + i, w)

    def run_progbuf(self, tag, words):
        self.clear_cmderr()
        self.write_progbuf(words)
        self.d.write(DM_COMMAND, 0x340000)          # aarsize=3, postexec
        for _ in range(4000):
            cs = self.abstractcs()
            if not ((cs >> 12) & 1):               # busy 清零即结束
                break
            time.sleep(0.005)
        cs = self.abstractcs()
        cmderr = (cs >> 8) & 7
        log('%s ran progbuf (%d words), abstractcs=0x%08x cmderr=%d, chars=%d'
            % (tag, len(words), cs, cmderr, self.d.nchars()))
        return cmderr

    def read_gpr(self, regno):
        self.clear_cmderr()
        self.d.write(DM_COMMAND, 0x320000 | 0x1000 | (regno & 0x1f))
        for _ in range(4000):
            cs = self.abstractcs()
            if not ((cs >> 12) & 1):
                break
            time.sleep(0.005)
        cs = self.abstractcs()
        if (cs >> 8) & 7:
            raise RuntimeError('GPR read x%d cmderr=%d' % (regno, (cs >> 8) & 7))
        return self.d.read(DM_DATA0)

    def resume(self):
        self.d.write(DM_DMCONTROL, 0x40000001)      # resumereq | dmactive
        for _ in range(200):
            if (self.status() >> 17) & 1:           # allresumeack
                return True
            time.sleep(0.02)
        return False


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 23334
    dtm = DTM(port)
    log('[tap] TAP reset, IR=DMI, idle 8')

    log('[dmi] dmcontrol(initial) = 0x%08x' % dtm.read(DM_DMCONTROL))
    dm = DM(dtm)
    dm.enable()
    log('[dmi] dmcontrol(after dmactive) = 0x%08x' % dtm.read(DM_DMCONTROL))
    dm.show_status('[dmi]')
    dm.show_abstractcs('[dmi]')

    if not dm.halt():
        log('[dmi] ERROR: haltreq did not reach allhalted')
        return 1
    dm.show_status('[dmi] after haltreq')

    cmderrs = {}
    cmderrs['P0'] = dm.run_progbuf('P0', P0)
    cmderrs['PA'] = dm.run_progbuf('PA', PA)
    cmderrs['PB'] = dm.run_progbuf('PB', PB)
    cmderrs['PC'] = dm.run_progbuf('PC', PC)        # ecall -> cmderr 3 正常
    cmderrs['PD'] = dm.run_progbuf('PD', PD)
    cmderrs['PE'] = dm.run_progbuf('PE', PE)

    phase1 = [dm.read_gpr(19), dm.read_gpr(20), dm.read_gpr(21)]
    phase2 = [dm.read_gpr(8), dm.read_gpr(9), dm.read_gpr(18)]
    log('[dmi] chars before phase reads = %d' % dtm.nchars())
    log('[dmi] phase1(ebreak) mepc/mcause/mtval = '
        '0x%016x 0x%016x 0x%016x' % tuple(phase1))
    log('[dmi] phase2(ecall)  mepc/mcause/mtval = '
        '0x%016x 0x%016x 0x%016x' % tuple(phase2))

    log('[dmi] chars before resume = %d' % dtm.nchars())
    if not dm.resume():
        log('[dmi] ERROR: resumereq did not reach allresumeack')
        return 1
    dm.show_status('[dmi] after resumereq')

    # 保持连接直到仿真结束（程序 halt -> emu 进程退出 -> socket 关闭）。
    # 不能直接 close：remote_bitbang 在 EOF 时会进入忙等，卡死仿真线程。
    t0 = time.time()
    while time.time() - t0 < 90:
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
