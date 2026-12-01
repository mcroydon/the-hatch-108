#!/usr/bin/env python3
"""
Generate high-resolution multi-size app icons for macOS (.icns), Windows (.ico),
and Godot/Linux/Web (.png) using only Python stdlib + macOS iconutil when available.
"""

import os
import shutil
import struct
import subprocess
import tempfile
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures")


def render_icon_rgba(size: int) -> bytes:
    """Render crisp vector-scaled 108 industrial split-flap icon at any square resolution."""
    buf = bytearray(size * size * 4)
    s = float(size)
    for y in range(size):
        ny = (y + 0.5) / s
        for x in range(size):
            nx = (x + 0.5) / s
            edge = min(nx, ny, 1.0 - nx, 1.0 - ny)
            # Rounded square mask for macOS Big Sur / Tahoe dock style
            cx = max(0.0, abs(nx - 0.5) - 0.34)
            cy = max(0.0, abs(ny - 0.5) - 0.34)
            corner_d = (cx * cx + cy * cy) ** 0.5
            if corner_d > 0.145:
                a = 0
                r = g = b = 0
            else:
                a = 255
                if corner_d > 0.132:
                    # Smooth anti-aliased edge
                    a = int(max(0.0, min(1.0, (0.145 - corner_d) / 0.013)) * 255)
                if corner_d > 0.115 or edge < 0.045:
                    # Gunmetal outer bezel
                    r, g, b = 36, 40, 44
                elif corner_d > 0.095 or edge < 0.085:
                    # Brushed steel bevel catching overhead fluorescent light
                    light = 1.15 - ny * 0.35
                    r = int(min(255, 74 * light))
                    g = int(min(255, 80 * light))
                    b = int(min(255, 86 * light))
                elif edge < 0.115:
                    r, g, b = 16, 18, 20
                else:
                    # Matte black split-flap card interior
                    shade = 22 if ny < 0.5 else 28
                    r, g, b = shade, shade + 2, shade + 3

                    # Glowing P39 green CRT phosphor accent bar along bottom
                    if 0.78 <= ny <= 0.835 and 0.19 <= nx <= 0.81:
                        r, g, b = 52, 232, 108

                    # Crisp geometric '1 0 8' digits
                    in_digit = False
                    if 0.25 <= ny <= 0.69:
                        # '1'
                        if 0.22 <= nx <= 0.295:
                            in_digit = True
                        elif 0.195 <= nx <= 0.295 and 0.25 <= ny <= 0.31:
                            in_digit = True
                        # '0'
                        elif 0.37 <= nx <= 0.58:
                            if nx <= 0.425 or nx >= 0.525 or ny <= 0.315 or ny >= 0.625:
                                in_digit = True
                        # '8'
                        elif 0.63 <= nx <= 0.83:
                            if (
                                nx <= 0.685
                                or nx >= 0.775
                                or ny <= 0.315
                                or ny >= 0.625
                                or (0.44 <= ny <= 0.50)
                            ):
                                in_digit = True

                    if in_digit:
                        val = 238 if ny < 0.5 else 222
                        r, g, b = val, val - 2, val - 8

                    # Mechanical center split seam & hinge shadow
                    if abs(ny - 0.485) <= 0.012:
                        r, g, b = 8, 9, 10
                    elif 0.497 < ny <= 0.515:
                        r = int(r * 0.62)
                        g = int(g * 0.62)
                        b = int(b * 0.62)

            idx = (y * size + x) * 4
            buf[idx : idx + 4] = bytes((r, g, b, a))
    return bytes(buf)


def encode_png(size: int, rgba: bytes) -> bytes:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        c = ctype + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    stride = size * 4
    for y in range(size):
        raw.append(0)
        raw.extend(rgba[y * stride : (y + 1) * stride])

    out = bytearray(b"\x89PNG\r\n\x1a\n")
    out.extend(chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)))
    out.extend(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
    out.extend(chunk(b"IEND", b""))
    return bytes(out)


def write_ico(path: str, png_by_size: dict[int, bytes]) -> None:
    sizes = sorted(png_by_size.keys())
    header = struct.pack("<HHH", 0, 1, len(sizes))
    entries = bytearray()
    payload = bytearray()
    offset = 6 + 16 * len(sizes)
    for sz in sizes:
        data = png_by_size[sz]
        dim = 0 if sz >= 256 else sz
        entries.extend(struct.pack("<BBBBHHII", dim, dim, 0, 0, 1, 32, len(data), offset))
        payload.extend(data)
        offset += len(data)
    with open(path, "wb") as f:
        f.write(header + bytes(entries) + bytes(payload))


def write_icns(path: str, png_by_size: dict[int, bytes]) -> None:
    """Write a standard Apple ICNS container with embedded PNG entries."""
    # Modern macOS ICNS PNG chunk types
    tags = [
        (b"icp4", 16),
        (b"icp5", 32),
        (b"icp6", 64),
        (b"ic07", 128),
        (b"ic08", 256),
        (b"ic09", 512),
        (b"ic10", 1024),
    ]
    body = bytearray()
    for tag, sz in tags:
        data = png_by_size[sz]
        body.extend(tag)
        body.extend(struct.pack(">I", 8 + len(data)))
        body.extend(data)
    header = b"icns" + struct.pack(">I", 8 + len(body))
    with open(path, "wb") as f:
        f.write(header + bytes(body))


def main() -> None:
    os.makedirs(TEX_DIR, exist_ok=True)
    needed_sizes = [16, 32, 48, 64, 128, 256, 512, 1024]
    pngs = {}
    for sz in needed_sizes:
        pngs[sz] = encode_png(sz, render_icon_rgba(sz))

    # Main 256x256 PNG icon for Godot / Linux / Web
    png_path = os.path.join(TEX_DIR, "icon.png")
    with open(png_path, "wb") as f:
        f.write(pngs[256])
    print(f"Wrote {png_path}")

    # Multi-resolution Windows .ico
    ico_path = os.path.join(TEX_DIR, "icon.ico")
    write_ico(ico_path, {sz: pngs[sz] for sz in [16, 32, 48, 64, 128, 256]})
    print(f"Wrote {ico_path}")

    # Multi-resolution macOS .icns
    icns_path = os.path.join(TEX_DIR, "icon.icns")
    write_icns(icns_path, pngs)
    print(f"Wrote {icns_path}")


if __name__ == "__main__":
    main()
