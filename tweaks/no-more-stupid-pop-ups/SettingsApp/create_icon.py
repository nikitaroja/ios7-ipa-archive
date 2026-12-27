#!/usr/bin/env python3
import struct
import sys
import zlib
from pathlib import Path


def png_chunk(kind, payload):
    body = kind + payload
    return struct.pack(">I", len(payload)) + body + struct.pack(">I", zlib.crc32(body) & 0xffffffff)


def render(size):
    pixels = bytearray()
    for y in range(size):
        for x in range(size):
            scale = size / 114.0
            background = (48, 112, 216)
            dialog = 22 * scale <= x < 92 * scale and 18 * scale <= y < 96 * scale
            if dialog:
                color = (255, 255, 255)
            elif 34 * scale <= x < 80 * scale and 72 * scale <= y < 77 * scale:
                color = (48, 112, 216)
            elif 43 * scale <= x < 71 * scale and 82 * scale <= y < 86 * scale:
                color = (48, 112, 216)
            elif 54 * scale <= x < 60 * scale and 34 * scale <= y < 59 * scale:
                color = (48, 112, 216)
            elif 54 * scale <= x < 60 * scale and 63 * scale <= y < 69 * scale:
                color = (48, 112, 216)
            else:
                color = background
            pixels.extend(color)
        pixels.append(0)
    header = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header) + png_chunk(b"IDAT", zlib.compress(bytes(pixels), 9)) + png_chunk(b"IEND", b"")


output = Path(sys.argv[1])
output.mkdir(parents=True, exist_ok=True)
(output / "Icon@2x.png").write_bytes(render(114))
(output / "Icon.png").write_bytes(render(57))
