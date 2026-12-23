#!/usr/bin/env python3
"""Two-frame clip used as the colour child of each test card.

Frame 1 is empty. Frame 2 places an 80x16 blue bar at (0, 0). The
document class calls gotoAndStop(1) before the first cache and
gotoAndStop(2) after it.
"""
import struct
import zlib
from pathlib import Path


def ui8(v):
    return struct.pack("<B", v)


def ui16(v):
    return struct.pack("<H", v)


def ui32(v):
    return struct.pack("<I", v)


class BitWriter:
    def __init__(self):
        self.bits = ""

    def ub(self, n, v):
        self.bits += format(v, f"0{n}b")

    def sb(self, n, v):
        if v < 0:
            v = (1 << n) + v
        self.bits += format(v & ((1 << n) - 1), f"0{n}b")

    def align(self):
        if len(self.bits) % 8:
            self.bits += "0" * (8 - len(self.bits) % 8)

    def bytes(self):
        self.align()
        return bytes(int(self.bits[i:i + 8], 2) for i in range(0, len(self.bits), 8))


def tag(code, data: bytes) -> bytes:
    if len(data) < 63:
        return ui16((code << 6) | len(data)) + data
    return ui16((code << 6) | 63) + ui32(len(data)) + data


def end_tag():
    return tag(0, b"")


def show_frame():
    return tag(1, b"")


def set_background(rgb):
    r, g, b = rgb
    return tag(9, bytes([r, g, b]))


def encode_rect(xmin, xmax, ymin, ymax):
    vals = [xmin, xmax, ymin, ymax]
    nbits = 1
    for v in vals:
        if v >= 0:
            nb = v.bit_length() + 1
        else:
            nb = (abs(v)).bit_length() + 1
        nbits = max(nbits, nb, 2)
    w = BitWriter()
    w.ub(5, nbits)
    for v in vals:
        w.sb(nbits, v)
    w.align()
    return w.bytes()


def matrix(tx=0, ty=0):
    w = BitWriter()
    w.ub(1, 0)  # no scale
    w.ub(1, 0)  # no rotate
    tvs = [int(tx), int(ty)]
    nbits = 0
    for v in tvs:
        if v >= 0:
            nb = v.bit_length() + 1
        else:
            nb = (abs(v)).bit_length() + 1
        nbits = max(nbits, nb, 1)
    w.ub(5, nbits)
    for v in tvs:
        w.sb(nbits, v)
    w.align()
    return w.bytes()


def define_shape3_rect(char_id, x, y, w, h, fill_rgb, alpha=255):
    r, g, b = fill_rgb
    fill_styles = bytes([1]) + bytes([0x00, r, g, b, alpha])
    line_styles = bytes([0])
    x0, y0, x1, y1 = x, y, x + w, y + h
    num_fill_bits = 1
    num_line_bits = 0
    sw = BitWriter()
    sw.ub(4, num_fill_bits)
    sw.ub(4, num_line_bits)
    sw.ub(1, 0)  # TypeFlag
    sw.ub(1, 0)  # NewStyles
    sw.ub(1, 0)  # LineStyle
    sw.ub(1, 1)  # FillStyle1
    sw.ub(1, 0)  # FillStyle0
    sw.ub(1, 1)  # MoveTo

    def sbits(v):
        if v >= 0:
            return v.bit_length() + 1
        return (abs(v)).bit_length() + 1

    mb = max(sbits(x0), sbits(y0), 1)
    sw.ub(5, mb)
    sw.sb(mb, x0)
    sw.sb(mb, y0)
    sw.ub(num_fill_bits, 1)

    def straight(dx, dy):
        sw.ub(1, 1)
        sw.ub(1, 1)
        nb = max(sbits(dx) if dx else 1, sbits(dy) if dy else 1, 2)
        sw.ub(4, nb - 2)
        if dx != 0 and dy != 0:
            sw.ub(1, 1)
            sw.sb(nb, dx)
            sw.sb(nb, dy)
        elif dx != 0:
            sw.ub(1, 0)
            sw.ub(1, 0)
            sw.sb(nb, dx)
        else:
            sw.ub(1, 0)
            sw.ub(1, 1)
            sw.sb(nb, dy)

    straight(x1 - x0, 0)
    straight(0, y1 - y0)
    straight(x0 - x1, 0)
    straight(0, y0 - y1)
    sw.ub(1, 0)  # END
    sw.ub(5, 0)
    sw.align()

    shape_bounds = encode_rect(x0, x1, y0, y1)
    data = ui16(char_id) + shape_bounds + fill_styles + line_styles + sw.bytes()
    return tag(32, data)


def place_object2(depth, char_id, mtx):
    flags = (1 << 2) | (1 << 1)  # HasMatrix, HasCharacter
    data = bytes([flags]) + ui16(depth) + ui16(char_id) + mtx
    return tag(26, data)


TW = 20
ID_BAR = 1
bar = define_shape3_rect(ID_BAR, 0, 0, 80 * TW, 16 * TW, (0x33, 0x99, 0xFF))

# Frame 1 empty, frame 2 places the bar.
frames = show_frame() + place_object2(1, ID_BAR, matrix(0, 0)) + show_frame()

width, height = 80, 16
header_rect = encode_rect(0, width * TW, 0, height * TW)
frame_rate = ui16(24 << 8)
tags = set_background((0x22, 0x66, 0xBB)) + bar + frames + end_tag()
body = header_rect + frame_rate + ui16(2) + tags
file_len = 8 + len(body)
out = b"CWS" + bytes([10]) + ui32(file_len) + zlib.compress(body)
dest = Path(__file__).resolve().parent / "frameChild.swf"
dest.write_bytes(out)
print("wrote", dest, "uncompressed", file_len, "compressed", len(out))
