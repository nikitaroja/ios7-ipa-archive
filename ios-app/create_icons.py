#!/usr/bin/env python3
import pathlib
import struct
import zlib


ROOT = pathlib.Path(__file__).resolve().parent.parent


def inside_rounded_rect(x, y, left, top, right, bottom, radius):
    center_x = min(max(x, left + radius), right - radius)
    center_y = min(max(y, top + radius), bottom - radius)
    return (x - center_x) ** 2 + (y - center_y) ** 2 <= radius ** 2


def inside_polygon(x, y, points):
    inside = False
    previous = points[-1]
    for current in points:
        if (current[1] > y) != (previous[1] > y):
            crossing = (previous[0] - current[0]) * (y - current[1]) / (
                previous[1] - current[1]
            ) + current[0]
            if x < crossing:
                inside = not inside
        previous = current
    return inside


def png_chunk(kind, data):
    return (
        struct.pack(">I", len(data))
        + kind
        + data
        + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    )


def make_icon(size):
    scale = 2
    high_size = size * scale
    pixels = bytearray()
    pale_blue = (192, 224, 255, 255)
    paper = (255, 255, 255, 255)
    ink = (28, 86, 151, 255)
    glyphs = {
        "I": ("111", "010", "010", "010", "010", "010", "111"),
        "P": ("110", "101", "101", "110", "100", "100", "100"),
        "A": ("010", "101", "101", "111", "101", "101", "101"),
    }

    for py in range(high_size):
        y = (py + 0.5) / high_size
        for px in range(high_size):
            x = (px + 0.5) / high_size
            blend = min(1.0, max(0.0, y * 0.78 + x * 0.12))
            color = (
                int(83 - 59 * blend),
                int(169 - 102 * blend),
                int(249 - 74 * blend),
                255,
            )

            if inside_rounded_rect(x, y, 0.245, 0.13, 0.755, 0.87, 0.045):
                color = paper
            if inside_polygon(x, y, ((0.605, 0.13), (0.755, 0.28), (0.605, 0.28))):
                color = pale_blue

            if 0.478 <= x <= 0.522 and 0.30 <= y <= 0.475:
                color = ink
            if inside_polygon(
                x, y, ((0.34, 0.445), (0.50, 0.605), (0.66, 0.445),
                       (0.565, 0.445), (0.565, 0.40), (0.435, 0.40),
                       (0.435, 0.445))
            ):
                color = ink
            if 0.355 <= x <= 0.645 and 0.625 <= y <= 0.645:
                color = ink

            if 0.345 <= y <= 0.78 and 0.30 <= x <= 0.70:
                cell_x = (x - 0.38) / 0.02
                cell_y = (y - 0.675) / 0.015
                letter_index = int(cell_x // 4)
                col = int(cell_x % 4)
                row = int(cell_y)
                if 0 <= letter_index < 3 and 0 <= row < 7 and col < 3:
                    if glyphs["IPA"[letter_index]][row][col] == "1":
                        color = ink

            pixels.extend(color)

    rows = bytearray()
    for y in range(size):
        rows.append(0)
        for x in range(size):
            samples = []
            for dy in range(scale):
                start = ((y * scale + dy) * high_size + x * scale) * 4
                for dx in range(scale):
                    offset = start + dx * 4
                    samples.append(pixels[offset:offset + 4])
            rows.extend(
                sum(sample[channel] for sample in samples) // len(samples)
                for channel in range(4)
            )

    return (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
        + png_chunk(b"IDAT", zlib.compress(rows, 9))
        + png_chunk(b"IEND", b"")
    )


def main():
    icons = {
        57: "Icon.png",
        114: "Icon@2x.png",
        72: "Icon-72.png",
        144: "Icon-72@2x.png",
        120: "Icon-60@2x.png",
        76: "Icon-76.png",
        152: "Icon-76@2x.png",
        167: "Icon-83.5@2x.png",
    }
    icon_dir = ROOT / "ios-app" / "Resources" / "Icons"
    icon_dir.mkdir(parents=True, exist_ok=True)
    for size, filename in icons.items():
        (icon_dir / filename).write_bytes(make_icon(size))
    (icon_dir / "CydiaIcon.png").write_bytes(make_icon(64))
    (ROOT / "icon.png").write_bytes(make_icon(512))


if __name__ == "__main__":
    main()
