#!/usr/bin/env python3
"""Render Issue #6467 waveform screenshots directly from the trimmed VCD."""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

try:
    import cairo
except ImportError:
    import cairocffi as cairo


CASE = Path(__file__).resolve().parents[1]
VCD = CASE / "evidence" / "sq-window-5455-5475.vcd"
OUT_DIR = CASE / "waveforms"


BG = (0.118, 0.118, 0.118)
PANEL = (0.145, 0.145, 0.149)
ROW_ALT = (0.129, 0.129, 0.133)
GRID = (0.235, 0.235, 0.243)
TEXT = (0.831, 0.831, 0.831)
MUTED = (0.525, 0.525, 0.525)
CYAN = (0.310, 0.757, 1.000)
GREEN = (0.537, 0.820, 0.522)
ORANGE = (0.910, 0.620, 0.220)
RED = (0.945, 0.300, 0.300)
YELLOW = (0.863, 0.863, 0.667)


@dataclass(frozen=True)
class Sample:
    time: int
    values: dict[str, str]


def parse_vcd(path: Path) -> tuple[dict[str, str], list[Sample]]:
    variables: dict[str, str] = {}
    current: dict[str, str] = {}
    samples: list[Sample] = []
    timestamp: int | None = None

    with path.open() as stream:
        for raw_line in stream:
            line = raw_line.rstrip("\n")
            if line.startswith("$var"):
                parts = line.split()
                if len(parts) >= 4:
                    variables[parts[4]] = parts[3]
                continue
            if line.startswith("#"):
                if timestamp is not None:
                    samples.append(Sample(timestamp, dict(current)))
                timestamp = int(line[1:])
                continue
            if not line or line.startswith("$"):
                continue
            scalar = re.match(r"([01xz])(\S+)$", line)
            if scalar:
                current[scalar.group(2)] = scalar.group(1)
                continue
            vector = re.match(r"[br]([0-9a-fA-Fxz]+)\s+(\S+)$", line)
            if vector:
                current[vector.group(2)] = vector.group(1)

    if timestamp is not None:
        samples.append(Sample(timestamp, dict(current)))
    return variables, samples


def find_id(variables: dict[str, str], suffix: str) -> str:
    matches = [identifier for name, identifier in variables.items() if name.endswith(suffix)]
    if len(matches) != 1:
        raise RuntimeError(f"expected one VCD variable ending with {suffix!r}, got {matches}")
    return matches[0]


def bit(value: str | None) -> int:
    if value not in ("0", "1"):
        raise RuntimeError(f"non-binary scalar in trimmed VCD: {value!r}")
    return int(value)


def integer(value: str | None) -> int:
    if value is None or "x" in value.lower() or "z" in value.lower():
        raise RuntimeError(f"non-integer vector in trimmed VCD: {value!r}")
    return int(value, 2)


def popcount(value: int) -> int:
    return bin(value).count("1")


class Signals:
    def __init__(self, variables: dict[str, str], samples: list[Sample]):
        self.samples = samples
        self.ids = {
            "deq": find_id(variables, "/physicalQueue/deqPtrExt_0_value"),
            "deq_next": find_id(variables, "/deqModule/io_deqPtrExtNext_0_value"),
            "rdata": find_id(variables, "/physicalQueue/rdataPtrExt_0_value"),
            "sq_deq": find_id(variables, "/deqModule/io_sqDeqCnt"),
            "sb0": find_id(variables, "/deqModule/deqPtrMoveFromSbuffer_0"),
            "sb1": find_id(variables, "/deqModule/deqPtrMoveFromSbuffer_1"),
            "inactive": find_id(variables, "/deqModule/deqPtrVectorInactiveMove"),
            "rdata_move": find_id(variables, "/deqModule/io_rdataPtrMoveCnt"),
            "dq_empty": find_id(variables, "/deqModule/dataQueue/io_empty"),
            "cancel3": find_id(variables, "/physicalQueue/deqCancel_3"),
            "ctrl3_dv": find_id(variables, "/physicalQueue/ctrlEntries_3_dataValid"),
            "ctrl3_av": find_id(variables, "/physicalQueue/ctrlEntries_3_addrValid"),
            "ctrl3_vi": find_id(variables, "/physicalQueue/ctrlEntries_3_vecInactive"),
            "ctrl3_cm": find_id(variables, "/physicalQueue/ctrlEntries_3_committed"),
        }

    def scalar(self, sample: Sample, name: str) -> int:
        return bit(sample.values.get(self.ids[name]))

    def vector(self, sample: Sample, name: str) -> int:
        return integer(sample.values.get(self.ids[name]))

    def sb_move(self, sample: Sample) -> int:
        return (self.scalar(sample, "sb1") << 1) | self.scalar(sample, "sb0")

    def inferred_uncache(self, sample: Sample) -> int:
        remaining = (
            self.vector(sample, "sq_deq")
            - popcount(self.sb_move(sample))
            - popcount(self.vector(sample, "inactive"))
        )
        if remaining < 0:
            raise RuntimeError(
                f"credit accounting underflow at {sample.time}: sqDeqCnt="
                f"{self.vector(sample, 'sq_deq')}, sb={self.sb_move(sample):02b}, "
                f"inactive={self.vector(sample, 'inactive'):02b}"
            )
        return remaining


def text(ctx: cairo.Context, x: float, y: float, value: str, size: float = 16,
         color: tuple[float, float, float] = TEXT, bold: bool = False,
         align: str = "left") -> None:
    ctx.select_font_face("Sans", cairo.FONT_SLANT_NORMAL,
                         cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    ctx.set_font_size(size)
    ctx.set_source_rgb(*color)
    extents = ctx.text_extents(value)
    if align == "center":
        x -= extents[2] / 2
    elif align == "right":
        x -= extents[2]
    ctx.move_to(x, y)
    ctx.show_text(value)


def rounded(ctx: cairo.Context, x: float, y: float, width: float, height: float, radius: float) -> None:
    radius = min(radius, width / 2, height / 2)
    ctx.new_sub_path()
    ctx.arc(x + radius, y + radius, radius, 3.141592653589793, 4.71238898038469)
    ctx.arc(x + width - radius, y + radius, radius, 4.71238898038469, 6.283185307179586)
    ctx.arc(x + width - radius, y + height - radius, radius, 0, 1.5707963267948966)
    ctx.arc(x + radius, y + height - radius, radius, 1.5707963267948966, 3.141592653589793)
    ctx.close_path()


@dataclass(frozen=True)
class Row:
    label: str
    description: str
    kind: str
    getter: object
    color: tuple[float, float, float] = CYAN
    inferred: bool = False
    bits: int = 6
    fmt: str = "dec"


def row_value(row: Row, signals: Signals, sample: Sample) -> int:
    return int(row.getter(signals, sample))


def draw_header(ctx: cairo.Context, width: float, title: str, subtitle: str) -> None:
    ctx.set_source_rgb(*PANEL)
    ctx.rectangle(0, 0, width, 132)
    ctx.fill()
    ctx.set_source_rgb(0.09, 0.09, 0.10)
    ctx.rectangle(0, 0, width, 38)
    ctx.fill()
    for index, color in enumerate(((0.92, 0.35, 0.32), (0.92, 0.72, 0.25), (0.35, 0.78, 0.38))):
        ctx.set_source_rgb(*color)
        ctx.arc(24 + 24 * index, 19, 6, 0, 6.283185307179586)
        ctx.fill()
    text(ctx, width / 2, 25, "Issue #6467  ·  StoreQueue waveform", 17, MUTED, align="center")
    text(ctx, 44, 76, title, 30, TEXT, bold=True)
    text(ctx, 44, 108, subtitle, 16, MUTED)


def draw_ruler(ctx: cairo.Context, left: float, right: float, top: float, samples: list[Sample]) -> float:
    width = (right - left) / len(samples)
    ctx.set_source_rgb(*GRID)
    ctx.set_line_width(1)
    ctx.move_to(left, top)
    ctx.line_to(right, top)
    ctx.stroke()
    for index, sample in enumerate(samples):
        x = left + index * width
        ctx.move_to(x, top - 8)
        ctx.line_to(x, top + 8)
        ctx.stroke()
        if index % 2 == 0 or len(samples) <= 6:
            text(ctx, x + width / 2, top - 14, str(sample.time), 12, MUTED, align="center")
    return width


def draw_highlights(ctx: cairo.Context, left: float, right: float, top: float, bottom: float,
                    column_width: float, spans: list[tuple[int, int, tuple[float, float, float]]]) -> None:
    for start, end, color in spans:
        ctx.set_source_rgba(*color, 0.13)
        ctx.rectangle(left + start * column_width, top,
                      (end - start + 1) * column_width, bottom - top)
        ctx.fill()


def draw_bus(ctx: cairo.Context, x0: float, x1: float, y: float, value: int, bits: int,
             fmt: str, color: tuple[float, float, float], inferred: bool = False) -> None:
    height = 34
    if inferred:
        ctx.set_source_rgba(*color, 0.10)
    else:
        ctx.set_source_rgba(*color, 0.08)
    rounded(ctx, x0 + 3, y - height / 2, max(1, x1 - x0 - 6), height, 5)
    ctx.fill_preserve()
    ctx.set_source_rgba(*color, 0.82)
    ctx.set_line_width(1.4)
    if inferred:
        ctx.set_dash([5, 4])
    ctx.stroke()
    ctx.set_dash([])
    rendered = str(value) if fmt == "dec" else f"{value:0{bits}b}"
    text(ctx, (x0 + x1) / 2, y + 5, rendered, 14 if bits > 1 else 16, color, bold=True, align="center")


def draw_scalar(ctx: cairo.Context, x0: float, x1: float, y: float, value: int,
                color: tuple[float, float, float]) -> None:
    low = y + 16
    high = y - 16
    level = high if value else low
    ctx.set_source_rgba(*color, 0.85 if value else 0.35)
    ctx.set_line_width(2.4)
    ctx.move_to(x0, level)
    ctx.line_to(x1, level)
    ctx.stroke()
    if value:
        ctx.set_source_rgba(*color, 0.12)
        ctx.rectangle(x0, high, x1 - x0, low - high)
        ctx.fill()


def draw_rows(ctx: cairo.Context, signals: Signals, samples: list[Sample], rows: list[Row],
              left: float, right: float, top: float, row_height: float,
              inferred_uncache: bool = False) -> float:
    column_width = (right - left) / len(samples)
    y = top
    for index, row in enumerate(rows):
        if index % 2 == 1:
            ctx.set_source_rgb(*ROW_ALT)
            ctx.rectangle(0, y, right, row_height)
            ctx.fill()
        ctx.set_source_rgba(*GRID, 0.75)
        ctx.set_line_width(1)
        ctx.move_to(0, y + row_height)
        ctx.line_to(right, y + row_height)
        ctx.stroke()

        ctx.set_source_rgb(*row.color)
        ctx.rectangle(26, y + row_height / 2 - 6, 12, 12)
        ctx.fill()
        text(ctx, 50, y + row_height / 2 - 2, row.label, 17, TEXT, bold=True)
        text(ctx, 50, y + row_height / 2 + 17, row.description, 12, MUTED)

        for sample_index, sample in enumerate(samples):
            x0 = left + sample_index * column_width
            x1 = x0 + column_width
            center = y + row_height / 2
            value = row_value(row, signals, sample)
            if row.kind == "bus":
                draw_bus(ctx, x0, x1, center, value, row.bits, row.fmt,
                         row.color, row.inferred)
            else:
                draw_scalar(ctx, x0 + 2, x1 - 2, center, value, row.color)
        y += row_height
    return y


def draw_grid(ctx: cairo.Context, left: float, right: float, top: float, bottom: float,
              samples: list[Sample]) -> None:
    width = (right - left) / len(samples)
    ctx.set_source_rgba(*GRID, 0.65)
    ctx.set_line_width(1)
    for index in range(len(samples) + 1):
        x = left + index * width
        ctx.move_to(x, top)
        ctx.line_to(x, bottom)
        ctx.stroke()
    ctx.move_to(left, top)
    ctx.line_to(left, bottom)
    ctx.stroke()
    ctx.move_to(right, top)
    ctx.line_to(right, bottom)
    ctx.stroke()


def badge(ctx: cairo.Context, x: float, y: float, number: int, color: tuple[float, float, float]) -> None:
    ctx.set_source_rgb(*color)
    ctx.arc(x, y, 13, 0, 6.283185307179586)
    ctx.fill()
    text(ctx, x, y + 5, str(number), 15, (0.08, 0.08, 0.08), bold=True, align="center")


def draw_legend(ctx: cairo.Context, width: float, top: float,
                items: list[tuple[int, tuple[float, float, float], str]]) -> None:
    ctx.set_source_rgb(*PANEL)
    ctx.rectangle(0, top, width, 120)
    ctx.fill()
    ctx.set_source_rgba(*GRID, 0.8)
    ctx.move_to(0, top)
    ctx.line_to(width, top)
    ctx.stroke()
    y = top + 30
    for number, color, text_value in items:
        badge(ctx, 44, y - 5, number, color)
        text(ctx, 70, y, text_value, 16, TEXT)
        y += 28
    text(ctx, width - 28, top + 112,
         "Samples are taken after each VCD timestamp change.  Source: evidence/sq-window-5455-5475.vcd",
         12, MUTED, align="right")


def outline_cell(ctx: cairo.Context, left: float, column_width: float, column: int,
                 row_top: float, row_height: float, color: tuple[float, float, float]) -> None:
    ctx.set_source_rgb(*color)
    ctx.set_line_width(3)
    rounded(ctx, left + column * column_width + 2, row_top + 2,
            column_width - 4, row_height - 4, 5)
    ctx.stroke()


def render_overview(signals: Signals) -> None:
    samples = [sample for sample in signals.samples if 5455 <= sample.time <= 5468]
    width, height = 2400, 940
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, height)
    ctx = cairo.Context(surface)
    ctx.set_source_rgb(*BG)
    ctx.paint()

    draw_header(
        ctx, width,
        "Pointer wrap window: deqPtr overtakes rdataPtr",
        "kunminghu-v3 68901834  ·  14 timestamp samples (ns)  ·  clock not dumped",
    )
    left, right = 410.0, width - 55.0
    rows_top = 190.0
    row_height = 67.0
    rows = [
        Row("deqPtrExt[0]", "physicalQueue/deqPtrExt_0", "bus", lambda s, x: s.vector(x, "deq"), CYAN),
        Row("rdataPtrExt[0]", "physicalQueue/rdataPtrExt_0", "bus", lambda s, x: s.vector(x, "rdata"), GREEN),
        Row("deqPtrExtNext[0]", "deqModule/io_deqPtrExtNext_0", "bus", lambda s, x: s.vector(x, "deq_next"), CYAN),
        Row("sqDeqCnt", "deqModule/io_sqDeqCnt", "bus", lambda s, x: s.vector(x, "sq_deq"), YELLOW),
        Row("Sbuffer move [1:0]", "deqPtrMoveFromSbuffer", "bus", lambda s, x: s.sb_move(x), GREEN, bits=2, fmt="bin"),
        Row("Inactive move [1:0]", "deqPtrVectorInactiveMove", "bus", lambda s, x: s.vector(x, "inactive"), ORANGE, bits=2, fmt="bin"),
        Row("dataQueue.empty", "deqModule/dataQueue/io_empty", "scalar", lambda s, x: s.scalar(x, "dq_empty"), MUTED),
        Row("deqCancel[3]", "physicalQueue/deqCancel_3", "scalar", lambda s, x: s.scalar(x, "cancel3"), RED),
        Row("uncache credit count", "inferred PopCount; mask/index not observed", "bus",
            lambda s, x: s.inferred_uncache(x), ORANGE, inferred=True, bits=2),
    ]

    column_width = (right - left) / len(samples)
    bottom = rows_top + len(rows) * row_height
    draw_highlights(ctx, left, right, rows_top, bottom, column_width, [
        (9, 9, YELLOW),
        (11, 11, ORANGE),
        (12, 12, RED),
    ])
    draw_grid(ctx, left, right, rows_top, bottom, samples)
    draw_ruler(ctx, left, right, rows_top, samples)
    draw_rows(ctx, signals, samples, rows, left, right, rows_top, row_height)

    # Emphasize the three evidentiary cells.
    outline_cell(ctx, left, column_width, 11, rows_top + 3 * row_height, row_height, ORANGE)
    outline_cell(ctx, left, column_width, 12, rows_top + 7 * row_height, row_height, RED)
    outline_cell(ctx, left, column_width, 11, rows_top + 8 * row_height, row_height, ORANGE)

    draw_legend(ctx, width, bottom, [
        (1, YELLOW, "5464: deqPtr=62, sqDeqCnt=2, nextDeq=(62+2) mod 64=0. Only low pointer values shown."),
        (2, ORANGE, "5466: sqDeqCnt=2; inactive mask 10 has PopCount=1; inferred uncache PopCount=1."),
        (3, RED, "5467: deqPtr=3 > rdataPtr=1; deqCancel[3]=1 and entry 3 has addrValid=0, vecInactive=0."),
    ])
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    surface.write_to_png(str(OUT_DIR / "issue6467-01.png"))


def render_zoom(signals: Signals) -> None:
    samples = [sample for sample in signals.samples if 5464 <= sample.time <= 5467]
    width, height = 2400, 1200
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, height)
    ctx = cairo.Context(surface)
    ctx.set_source_rgb(*BG)
    ctx.paint()

    draw_header(
        ctx, width,
        "Double credit and double-deq assertion window",
        "5464-5467  ·  inactive move plus inferred uncacheMove makes deqPtr jump from 1 to 3",
    )
    left, right = 430.0, width - 55.0
    rows_top = 195.0
    row_height = 78.0
    rows = [
        Row("deqPtrExt[0]", "physicalQueue/deqPtrExt_0", "bus", lambda s, x: s.vector(x, "deq"), CYAN),
        Row("rdataPtrExt[0]", "physicalQueue/rdataPtrExt_0", "bus", lambda s, x: s.vector(x, "rdata"), GREEN),
        Row("deqPtrExtNext[0]", "deqModule/io_deqPtrExtNext_0", "bus", lambda s, x: s.vector(x, "deq_next"), CYAN),
        Row("sqDeqCnt", "deqModule/io_sqDeqCnt", "bus", lambda s, x: s.vector(x, "sq_deq"), YELLOW),
        Row("Sbuffer move [1:0]", "deqPtrMoveFromSbuffer", "bus", lambda s, x: s.sb_move(x), GREEN, bits=2, fmt="bin"),
        Row("Inactive move [1:0]", "deqPtrVectorInactiveMove", "bus", lambda s, x: s.vector(x, "inactive"), ORANGE, bits=2, fmt="bin"),
        Row("uncache credit count", "inferred PopCount; mask/index not observed", "bus",
            lambda s, x: s.inferred_uncache(x), ORANGE, inferred=True, bits=2),
        Row("deqCancel[3]", "physicalQueue/deqCancel_3", "scalar", lambda s, x: s.scalar(x, "cancel3"), RED),
        Row("entry3.addrValid", "ctrlEntries_3_addrValid", "scalar", lambda s, x: s.scalar(x, "ctrl3_av"), MUTED),
        Row("entry3.vecInactive", "ctrlEntries_3_vecInactive", "scalar", lambda s, x: s.scalar(x, "ctrl3_vi"), MUTED),
        Row("entry3.committed", "ctrlEntries_3_committed", "scalar", lambda s, x: s.scalar(x, "ctrl3_cm"), MUTED),
    ]

    column_width = (right - left) / len(samples)
    bottom = rows_top + len(rows) * row_height
    draw_highlights(ctx, left, right, rows_top, bottom, column_width, [
        (0, 0, YELLOW),
        (2, 2, ORANGE),
        (3, 3, RED),
    ])
    draw_grid(ctx, left, right, rows_top, bottom, samples)
    draw_ruler(ctx, left, right, rows_top, samples)
    draw_rows(ctx, signals, samples, rows, left, right, rows_top, row_height)

    # 5466: the double-credit cycle. 5467: the resulting assertion cycle.
    outline_cell(ctx, left, column_width, 2, rows_top + 3 * row_height, row_height, ORANGE)
    outline_cell(ctx, left, column_width, 2, rows_top + 5 * row_height, row_height, ORANGE)
    outline_cell(ctx, left, column_width, 2, rows_top + 6 * row_height, row_height, ORANGE)
    outline_cell(ctx, left, column_width, 3, rows_top + 7 * row_height, row_height, RED)

    draw_legend(ctx, width, bottom, [
        (1, YELLOW, "5464: wrap point. deqPtrNext=0; the following state has both pointers at 0."),
        (2, ORANGE, "5466: sqDeqCnt=2 = 1 inactive credit + 1 inferred uncache credit; nextDeq=3, rdata stays at 1."),
        (3, RED, "5467: deqPtr=3 > rdataPtr=1. deqCancel[3]=1 while entry3 addrValid/vecInactive/committed are all 0."),
    ])
    surface.write_to_png(str(OUT_DIR / "issue6467-02.png"))


def main() -> None:
    variables, samples = parse_vcd(VCD)
    signals = Signals(variables, samples)
    render_overview(signals)
    render_zoom(signals)
    print(f"wrote {OUT_DIR / 'issue6467-01.png'}")
    print(f"wrote {OUT_DIR / 'issue6467-02.png'}")


if __name__ == "__main__":
    main()
