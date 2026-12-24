#!/usr/bin/env python3
"""Drive the XiangShan JTAG Remote Bitbang debug sequence for issue 6971.

Two debug sessions are driven:
  1. haltreq Debug Mode entry (cause 3) -> run debug_session1 (sets
     dcsr.CETRIG=1, dpc=m_resume, session_flag=1, prints D1, ebreak),
     then resume so dret returns to m_resume.
  2. after the single TRIGGER UART marker, wait for the critical-error Debug
     Mode entry to halt the hart, then run debug_session2 (prints RESULT,
     CRIT_ENTRY, BEFORE_CLEAR, clears dcsr.CETRIG and must stall on the
     buggy RTL until the cycle limit).

Only --port and --emu-log are required so the isolated rerun can invoke
this script with package-relative arguments.
"""

import argparse
import socket
import threading
import time
from pathlib import Path


DMI_DMCONTROL = 0x10
DMI_DMSTATUS = 0x11
DMI_ABSTRACTCS = 0x16
DMI_COMMAND = 0x17
DMI_PROGBUF0 = 0x20

DMCONTROL_ACTIVE = 0x00000001
DMCONTROL_HALTREQ = 0x80000000
DMCONTROL_RESUMEREQ = 0x40000000
ABSTRACT_POSTEXEC = (3 << 20) | (1 << 18) | 0x1000
PROGBUF_WORDS = [
    0x800022B7,  # lui t0, 0x80002
    0x02029293,  # slli t0, t0, 32
    0x0202D293,  # srli t0, t0, 32
    0x00028067,  # jr t0
    0x00100073,  # ebreak
]


def log(message: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {message}", flush=True)


class RemoteBitbang:
    def __init__(self, host: str, port: int, connect_timeout: float = 600.0):
        deadline = time.monotonic() + connect_timeout
        last_error = None
        while time.monotonic() < deadline:
            try:
                self.sock = socket.create_connection((host, port), timeout=2.0)
                self.sock.settimeout(300.0)
                self._lock = threading.Lock()
                self._stop = threading.Event()
                self._pause = threading.Event()
                self._thread = None
                return
            except OSError as exc:
                last_error = exc
                time.sleep(0.05)
        raise RuntimeError(f"cannot connect to RBB {host}:{port}: {last_error}")

    def start_keepalive(self) -> None:
        if self._thread is None:
            self._thread = threading.Thread(target=self._keepalive_loop, daemon=True)
            self._thread.start()

    def stop_keepalive(self) -> None:
        self._pause.set()
        self._stop.set()
        if self._thread is not None:
            self._thread.join(timeout=5.0)
            self._thread = None

    def _keepalive_loop(self) -> None:
        while not self._stop.is_set():
            if self._pause.is_set():
                time.sleep(0.0001)
                continue
            with self._lock:
                if self._stop.is_set():
                    break
                if self._pause.is_set():
                    continue
                try:
                    self.sock.sendall(b"R")
                    chunk = self.sock.recv(1)
                except OSError:
                    break
                if not chunk:
                    break

    def close(self) -> None:
        self._pause.set()
        self.stop_keepalive()
        try:
            with self._lock:
                self.sock.sendall(b"Q")
        except OSError:
            pass
        try:
            self.sock.close()
        except OSError:
            pass

    def batch(self) -> "_Batch":
        return _Batch(self)

    def send_wait(self, data: bytes, rx_count: int) -> bytes:
        if self._thread is not None:
            self._pause.set()
        try:
            with self._lock:
                if data:
                    self.sock.sendall(data)
                out = bytearray()
                while len(out) < rx_count:
                    chunk = self.sock.recv(rx_count - len(out))
                    if not chunk:
                        raise RuntimeError("RBB connection closed while reading TDO")
                    out.extend(chunk)
                return bytes(out)
        finally:
            if self._thread is not None:
                self._pause.clear()


class _Batch:
    def __init__(self, rbb: RemoteBitbang):
        self.rbb = rbb
        self.tx = bytearray()
        self.rx_count = 0

    def pin(self, tck: int, tms: int, tdi: int) -> None:
        self.tx.append(ord("0") + ((tck & 1) << 2) + ((tms & 1) << 1) + (tdi & 1))

    def read(self) -> None:
        self.tx.append(ord("R"))
        self.rx_count += 1

    def pulse(self, tms: int, tdi: int, read_before: bool = False) -> None:
        self.pin(0, tms, tdi)
        if read_before:
            self.read()
        self.pin(1, tms, tdi)
        self.pin(0, tms, tdi)

    def flush(self) -> bytes:
        data = bytes(self.tx)
        self.tx.clear()
        out = self.rbb.send_wait(data, self.rx_count)
        self.rx_count = 0
        return out


class JtagTap:
    DMI_ACCESS = 0x11
    DTM_INFO = 0x10
    IDCODE = 0x01
    DMI_BITS = 41

    def __init__(self, rbb: RemoteBitbang):
        self.rbb = rbb
        self.instruction = self.IDCODE

    def reset(self) -> None:
        batch = self.rbb.batch()
        for _ in range(8):
            batch.pulse(1, 1)
        batch.pulse(0, 0)
        batch.flush()
        self.instruction = self.IDCODE

    def idle(self, cycles: int = 1) -> None:
        if cycles <= 0:
            return
        batch = self.rbb.batch()
        for _ in range(cycles):
            batch.pulse(0, 0)
        batch.flush()

    def shift_ir(self, ir: int, nbits: int = 5) -> int:
        batch = self.rbb.batch()
        batch.pulse(1, 0)
        batch.pulse(1, 0)
        batch.pulse(0, 0)
        batch.pulse(0, 0)
        for index in range(nbits):
            batch.pulse(1 if index == nbits - 1 else 0, (ir >> index) & 1, read_before=True)
        batch.pulse(1, 0)
        batch.pulse(0, 0)
        response = batch.flush()
        self.instruction = ir
        value = 0
        for index, char in enumerate(response):
            if char == ord("1"):
                value |= 1 << index
        return value

    def shift_dr(self, value: int, nbits: int) -> int:
        batch = self.rbb.batch()
        batch.pulse(1, 0)
        batch.pulse(0, 0)
        batch.pulse(0, 0)
        for index in range(nbits):
            batch.pulse(1 if index == nbits - 1 else 0, (value >> index) & 1, read_before=True)
        batch.pulse(1, 0)
        batch.pulse(0, 0)
        response = batch.flush()
        captured = 0
        for index, char in enumerate(response):
            if char == ord("1"):
                captured |= 1 << index
        return captured

    def dmi_reset(self) -> None:
        if self.instruction != self.DTM_INFO:
            self.shift_ir(self.DTM_INFO)
        self.shift_dr(1 << 16, 32)
        self.idle(2)

    def dmi_access(self, op: int, addr: int, data: int = 0) -> tuple[int, int, int]:
        if self.instruction != self.DMI_ACCESS:
            self.shift_ir(self.DMI_ACCESS)
        value = ((addr & 0x7F) << 34) | ((data & 0xFFFFFFFF) << 2) | (op & 3)
        self.shift_dr(value, self.DMI_BITS)
        self.idle(8)
        captured = self.shift_dr(0, self.DMI_BITS)
        return captured & 3, (captured >> 2) & 0xFFFFFFFF, (captured >> 34) & 0x7F

    def dmi_write(self, addr: int, data: int, retries: int = 8) -> None:
        for attempt in range(retries):
            response, _, _ = self.dmi_access(2, addr, data)
            if response == 0:
                self.idle(2)
                return
            if response == 3:
                self.dmi_reset()
                self.idle(8)
                continue
            raise RuntimeError(f"DMI write addr=0x{addr:x} failed resp={response} attempt={attempt}")
        raise RuntimeError(f"DMI write addr=0x{addr:x} remained busy")

    def dmi_read(self, addr: int, retries: int = 8) -> int:
        for attempt in range(retries):
            response, data, _ = self.dmi_access(1, addr, 0)
            if response == 0:
                return data
            if response == 3:
                self.dmi_reset()
                self.idle(8)
                continue
            raise RuntimeError(f"DMI read addr=0x{addr:x} failed resp={response} attempt={attempt}")
        raise RuntimeError(f"DMI read addr=0x{addr:x} remained busy")


def wait_for_marker(
    path: Path,
    marker: bytes,
    timeout: float,
    start_offset: int = 0,
) -> int:
    deadline = time.monotonic() + timeout
    last_report = 0.0
    while time.monotonic() < deadline:
        if path.exists():
            try:
                text = path.read_bytes()
            except OSError:
                text = b""
            pos = text.find(marker, start_offset)
            if pos != -1:
                return pos + len(marker)
            if time.monotonic() - last_report >= 10.0:
                elapsed = timeout - (deadline - time.monotonic())
                tail = text[-120:].decode(errors="replace").replace("\n", "\\n")
                log(f"waiting for {marker!r} ({elapsed:.1f}s elapsed, log={len(text)}B, tail={tail!r})")
                last_report = time.monotonic()
        time.sleep(0.2)
    raise RuntimeError(f"timeout waiting for marker {marker!r} in {path}")


def wait_halted(tap: JtagTap, attempts: int, delay: float, tag: str) -> int:
    for attempt in range(attempts):
        dmstatus = tap.dmi_read(DMI_DMSTATUS)
        log(f"dmstatus=0x{dmstatus:08x} attempt={attempt} ({tag})")
        if dmstatus & (1 << 9) or dmstatus & (1 << 8):
            return dmstatus
        time.sleep(delay)
    raise RuntimeError(f"hart did not halt ({tag})")


def drive_jtag(
    port: int,
    emu_log: Path,
    ready_timeout: float,
    d_timeout: float,
    trigger_timeout: float,
    resume_hold: float,
) -> tuple[RemoteBitbang, int]:
    rbb = RemoteBitbang("127.0.0.1", port, connect_timeout=ready_timeout)
    tap = JtagTap(rbb)
    try:
        tap.reset()
        log("TAP reset complete")
        rbb.start_keepalive()

        boot_end = wait_for_marker(emu_log, b"BOOT\n", ready_timeout, start_offset=0)
        log("observed UART BOOT")

        tap.dmi_write(DMI_DMCONTROL, DMCONTROL_ACTIVE)
        dmcontrol = tap.dmi_read(DMI_DMCONTROL)
        log(f"wrote dmcontrol.dmactive=1 (readback=0x{dmcontrol:08x})")
        if not (dmcontrol & DMCONTROL_ACTIVE):
            raise RuntimeError(f"dmactive did not stick: 0x{dmcontrol:08x}")

        for index, word in enumerate(PROGBUF_WORDS):
            tap.dmi_write(DMI_PROGBUF0 + index, word)
        log("wrote PROGBUF trampoline (lui/slli/srli/jr/ebreak) via DMI")

        ready_end = wait_for_marker(emu_log, b"READY\n", ready_timeout, start_offset=boot_end)
        log("observed UART READY")

        # ---- Debug session 1: haltreq, cause 3 ----
        tap.dmi_write(DMI_DMCONTROL, DMCONTROL_ACTIVE | DMCONTROL_HALTREQ)
        log("wrote dmcontrol.haltreq=1")
        wait_halted(tap, 3, 0.5, "session1")

        tap.dmi_write(DMI_COMMAND, ABSTRACT_POSTEXEC)
        log(f"wrote command=0x{ABSTRACT_POSTEXEC:08x} (postexec, session1)")

        try:
            d1_end = wait_for_marker(emu_log, b"D1\n", d_timeout, start_offset=ready_end)
        except RuntimeError:
            try:
                dmstatus = tap.dmi_read(DMI_DMSTATUS)
                abstractcs = tap.dmi_read(DMI_ABSTRACTCS)
                log(f"diag dmstatus=0x{dmstatus:08x} abstractcs=0x{abstractcs:08x}")
            except Exception as exc:
                log(f"diag DMI read failed: {exc}")
            raise
        log("observed debug session 1 marker D1")
        time.sleep(resume_hold)

        tap.dmi_write(DMI_DMCONTROL, DMCONTROL_ACTIVE)
        log("cleared dmcontrol.haltreq")
        tap.dmi_write(DMI_DMCONTROL, DMCONTROL_ACTIVE | DMCONTROL_RESUMEREQ)
        log("wrote dmcontrol.resumereq=1")

        # ---- m_resume prints TRIGGER, then the ECALL sequence enters
        #      critical-error Debug Mode and halts the hart. ----
        trigger_end = wait_for_marker(emu_log, b"TRIGGER\n", trigger_timeout, start_offset=d1_end)
        log("observed TRIGGER marker")

        wait_halted(tap, 20, 0.5, "session2")

        tap.dmi_write(DMI_COMMAND, ABSTRACT_POSTEXEC)
        log(f"wrote command=0x{ABSTRACT_POSTEXEC:08x} (postexec, session2)")
    except Exception:
        rbb.close()
        raise
    return rbb, trigger_end


def wait_for_terminal(emu_log: Path, timeout: float) -> None:
    terminal_markers = (
        b"HIT BAD TRAP",
        b"HIT GOOD TRAP",
        b"ABORT at pc",
        b"EXCEEDING CYCLE/INSTR LIMIT",
        b"Host time spent:",
    )
    deadline = time.monotonic() + timeout
    terminal_seen = None
    while time.monotonic() < deadline:
        if emu_log.exists():
            try:
                text = emu_log.read_bytes()
            except OSError:
                text = b""
            if any(marker in text for marker in terminal_markers):
                if terminal_seen is None:
                    terminal_seen = time.monotonic()
                    log("observed terminal emulator marker; keeping JTAG alive for flush")
                if time.monotonic() - terminal_seen >= 5.0:
                    return
        time.sleep(0.5)
    raise RuntimeError(f"timeout waiting for emulator terminal marker in {emu_log}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=23334)
    parser.add_argument("--emu-log", type=Path, required=True)
    parser.add_argument("--ready-timeout", type=float, default=900.0)
    parser.add_argument("--d-timeout", type=float, default=300.0)
    parser.add_argument("--trigger-timeout", type=float, default=600.0)
    parser.add_argument("--post-timeout", type=float, default=1500.0)
    parser.add_argument("--resume-hold", type=float, default=0.2)
    args = parser.parse_args()

    rbb = None
    try:
        rbb, _ = drive_jtag(
            args.port,
            args.emu_log,
            args.ready_timeout,
            args.d_timeout,
            args.trigger_timeout,
            args.resume_hold,
        )
        wait_for_terminal(args.emu_log, args.post_timeout)
        return 0
    finally:
        if rbb is not None:
            rbb.close()


if __name__ == "__main__":
    raise SystemExit(main())
