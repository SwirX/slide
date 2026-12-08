"""Deterministic raster assets for image fixtures.

Written as raw PNG bytes rather than generated with an imaging library so the
generator has no dependency beyond python-pptx and produces identical bytes on
every machine.
"""

from __future__ import annotations

import struct
import zlib
from pathlib import Path


def write_solid_png(
    destination: Path,
    width: int,
    height: int,
    rgb: tuple[int, int, int],
) -> Path:
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(_encode_solid_png(width, height, rgb))
    return destination


def write_checker_png(
    destination: Path,
    width: int,
    height: int,
    rgb_a: tuple[int, int, int],
    rgb_b: tuple[int, int, int],
    cell: int = 16,
) -> Path:
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(_encode_checker_png(width, height, rgb_a, rgb_b, cell))
    return destination


def _encode_solid_png(
    width: int, height: int, rgb: tuple[int, int, int]
) -> bytes:
    row = bytes(rgb) * width
    raw = b"".join(b"\x00" + row for _ in range(height))
    return _assemble_png(width, height, raw)


def _encode_checker_png(
    width: int,
    height: int,
    rgb_a: tuple[int, int, int],
    rgb_b: tuple[int, int, int],
    cell: int,
) -> bytes:
    rows = []
    for y in range(height):
        pixels = bytearray()
        for x in range(width):
            use_a = ((x // cell) + (y // cell)) % 2 == 0
            pixels.extend(rgb_a if use_a else rgb_b)
        rows.append(b"\x00" + bytes(pixels))
    return _assemble_png(width, height, b"".join(rows))


def _assemble_png(width: int, height: int, raw_scanlines: bytes) -> bytes:
    header = struct.pack(">2I5B", width, height, 8, 2, 0, 0, 0)
    return b"".join(
        [
            b"\x89PNG\r\n\x1a\n",
            _chunk(b"IHDR", header),
            _chunk(b"IDAT", zlib.compress(raw_scanlines, 9)),
            _chunk(b"IEND", b""),
        ]
    )


def _chunk(tag: bytes, payload: bytes) -> bytes:
    return (
        struct.pack(">I", len(payload))
        + tag
        + payload
        + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
    )
