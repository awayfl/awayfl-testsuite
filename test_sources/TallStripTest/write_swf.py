#!/usr/bin/env python3
"""Minimal SWF 10 tag writer: shapes, sprites, PlaceObject3 with cacheAsBitmap,
filters and colour transforms. Shared text, copied into each test's write_swf.py."""
import struct
import zlib

TW = 20  # twips per pixel


class BitWriter:
    def __init__(self):
        self.bits = ''

    def ub(self, n, v):
        self.bits += format(v, f'0{n}b')

    def sb(self, n, v):
        if v < 0:
            v = (1 << n) + v
        self.bits += format(v & ((1 << n) - 1), f'0{n}b')

    def bytes(self):
        if len(self.bits) % 8:
            self.bits += '0' * (8 - len(self.bits) % 8)
        return bytes(int(self.bits[i:i + 8], 2) for i in range(0, len(self.bits), 8))


def sbits(v):
    return max(abs(v).bit_length() + 1, 1)


def ui16(v):
    return struct.pack('<H', v)


def ui32(v):
    return struct.pack('<I', v)


def fixed16(v):
    return struct.pack('<i', int(round(v * 65536)))


def fixed8(v):
    return struct.pack('<h', int(round(v * 256)))


def tag(code, data):
    if len(data) < 63:
        return ui16((code << 6) | len(data)) + data
    return ui16((code << 6) | 63) + ui32(len(data)) + data


def end_tag():
    return tag(0, b'')


def show_frame():
    return tag(1, b'')


def set_background(rgb):
    return tag(9, bytes(rgb))


def file_attributes():
    # ActionScript3 flag only (no ABC): selects the AVM2 timeline path, which
    # applies PlaceObject3 filters and cacheAsBitmap.
    return tag(69, ui32(0x08))


def encode_rect(xmin, xmax, ymin, ymax):
    nbits = max(2, *(sbits(v) for v in (xmin, xmax, ymin, ymax)))
    w = BitWriter()
    w.ub(5, nbits)
    for v in (xmin, xmax, ymin, ymax):
        w.sb(nbits, v)
    return w.bytes()


def matrix(tx=0, ty=0):
    """Translation-only MATRIX, tx/ty in pixels."""
    w = BitWriter()
    w.ub(1, 0)  # HasScale
    w.ub(1, 0)  # HasRotate
    t = [int(round(tx * TW)), int(round(ty * TW))]
    nbits = max(1, *(sbits(v) for v in t))
    w.ub(5, nbits)
    for v in t:
        w.sb(nbits, v)
    return w.bytes()


def cxform_alpha(r=1.0, g=1.0, b=1.0, a=1.0):
    """CXFORMWITHALPHA with multiply terms only (8.8 fixed)."""
    vals = [int(round(x * 256)) for x in (r, g, b, a)]
    nbits = max(1, *(sbits(v) for v in vals))
    w = BitWriter()
    w.ub(1, 0)  # HasAddTerms
    w.ub(1, 1)  # HasMultTerms
    w.ub(4, nbits)
    for v in vals:
        w.sb(nbits, v)
    return w.bytes()


def glow_filter(rgb, alpha, blur, strength, quality):
    """GLOWFILTER (filter id 2), outer, composite source."""
    data = bytes([2]) + bytes(rgb) + bytes([int(round(alpha * 255))])
    data += fixed16(blur) + fixed16(blur) + fixed8(strength)
    data += bytes([(1 << 5) | (quality & 0x1f)])
    return data


def filter_list(filters):
    return bytes([len(filters)]) + b''.join(filters)


def place_object3(depth, char_id=None, mtx=None, cxform=None, name=None,
                  filters=None, cache_as_bitmap=False, move=False):
    """PlaceObject3 (tag 70). Field order: CharacterId, Matrix,
    ColorTransform, Name, FilterList, BitmapCache."""
    flags1 = ((name is not None) << 5) | ((cxform is not None) << 3) \
        | ((mtx is not None) << 2) | ((char_id is not None) << 1) | int(move)
    flags2 = (int(cache_as_bitmap) << 2) | int(filters is not None)
    data = bytes([flags1, flags2]) + ui16(depth)
    if char_id is not None:
        data += ui16(char_id)
    if mtx is not None:
        data += mtx
    if cxform is not None:
        data += cxform
    if name is not None:
        data += name.encode('utf-8') + b'\x00'
    if filters is not None:
        data += filters
    if cache_as_bitmap:
        data += bytes([1])
    return tag(70, data)


def place_object2(depth, char_id, mtx, name=None):
    flags = ((name is not None) << 5) | (1 << 2) | (1 << 1)
    data = bytes([flags]) + ui16(depth) + ui16(char_id) + mtx
    if name is not None:
        data += name.encode('utf-8') + b'\x00'
    return tag(26, data)


def define_rect_shape(char_id, w, h, rgb):
    """DefineShape3 (tag 32): solid w x h rectangle at the origin (pixels)."""
    w, h = w * TW, h * TW
    styles = bytes([1, 0x00]) + bytes(rgb) + bytes([255]) + bytes([0])
    sw = BitWriter()
    sw.ub(4, 1)  # NumFillBits
    sw.ub(4, 0)  # NumLineBits
    sw.ub(1, 0); sw.ub(1, 0); sw.ub(1, 0); sw.ub(1, 1); sw.ub(1, 0); sw.ub(1, 1)
    sw.ub(5, 2); sw.sb(2, 0); sw.sb(2, 0)  # MoveTo 0,0
    sw.ub(1, 1)  # FillStyle1 = 1

    def edge(dx, dy):
        sw.ub(1, 1); sw.ub(1, 1)
        nb = max(sbits(dx or dy), 2)
        sw.ub(4, nb - 2)
        sw.ub(1, 0)
        sw.ub(1, 0 if dx else 1)
        sw.sb(nb, dx or dy)

    edge(w, 0); edge(0, h); edge(-w, 0); edge(0, -h)
    sw.ub(6, 0)
    return tag(32, ui16(char_id) + encode_rect(0, w, 0, h) + styles + sw.bytes())


def define_sprite(char_id, frame_tags, frame_count=1):
    return tag(39, ui16(char_id) + ui16(frame_count) + frame_tags + end_tag())


def write_swf(path, width, height, fps, frame_count, tags, background=(34, 102, 187)):
    body = encode_rect(0, width * TW, 0, height * TW) + ui16(fps << 8) + ui16(frame_count)
    body += file_attributes() + set_background(background) + tags + end_tag()
    out = b'CWS' + bytes([10]) + ui32(8 + len(body)) + zlib.compress(body)
    open(path, 'wb').write(out)
    return len(out)


# Shared timeline: 24 fps, 96 frames (4 s loop).
#   frames  1-24  start state, cache is built
#   frame  25     the change under test (move, or move + new filter)
#   frames 25-72  hold: the cache must already show the new state
#   frame  73     alpha 0.99 forces a full recache
#   frame  74     alpha back to 1.0: frames 74-96 are the reference image
FPS = 24
FRAMES = 96
CHANGE_FRAME = 25
REFRESH_FRAME = 73


def timeline(depth, place_start, change, refresh_alpha=0.99):
    """place_start: PlaceObject3 bytes for frame 1. change: PlaceObject3 bytes
    (move=True) for CHANGE_FRAME. Returns the main-timeline tag bytes."""
    out = b''
    for f in range(1, FRAMES + 1):
        if f == 1:
            out += place_start
        elif f == CHANGE_FRAME:
            out += change
        elif f == REFRESH_FRAME:
            out += place_object3(depth, cxform=cxform_alpha(a=refresh_alpha), move=True)
        elif f == REFRESH_FRAME + 1:
            out += place_object3(depth, cxform=cxform_alpha(), move=True)
        out += show_frame()
    return out


# ---------------------------------------------------------------------------
# Tall strip: a cacheAsBitmap strip of 30 coloured bands (120 x 1500 px)
# with a white GlowFilter (blur 20), much taller than the stage, so its
# cache is clipped at the top and bottom of the view. Moved +100 px in y on
# CHANGE_FRAME.

OUT = 'tallStripTest.swf'
ID_STRIP = 100

tags = b''
inner = b''
for i in range(30):
    rgb = ((i * 53) % 256, (i * 97) % 256, (i * 151) % 256)
    tags += define_rect_shape(i + 1, 120, 50, rgb)
    inner += place_object2(i + 1, i + 1, matrix(0, i * 50))
tags += define_sprite(ID_STRIP, inner + show_frame())
glow = filter_list([glow_filter((255, 255, 255), 1.0, 20, 2, 1)])

tags += timeline(
    1,
    place_object3(1, ID_STRIP, matrix(215, -550), name='strip', filters=glow, cache_as_bitmap=True),
    place_object3(1, mtx=matrix(215, -450), move=True),
)

if __name__ == '__main__':
    from pathlib import Path
    path = Path(__file__).resolve().parent / OUT
    print('wrote', path, write_swf(str(path), 550, 400, FPS, FRAMES, tags), 'bytes')
