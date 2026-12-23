#!/usr/bin/env python3
"""Write timelineMaskClip.swf with two exported symbols.

TimelineMaskedClip: its timeline places a clip-depth mask (depth 1,
clipDepth 3) over a content shape (depth 2). OrphanMaskTest embeds it so
the masked shape has a timeline mask, not a script mask.

TimelineMaskedNamed: the same layout, but the mask (a 120x90 rectangle
placed at (60, 40)) is named "maskShape" and the content is a named
sprite, "content", placed at (30, 20), holding the 260x180 shape. OrphanMaskTest removes or
moves "maskShape" by script and then shows or draws "content".

TimelineMaskedNamedSprite: as TimelineMaskedNamed, but "maskShape" is a
sprite holding the rectangle, for the panel that moves the mask with
addChild."""
import struct
from pathlib import Path

TW = 20

class Bits:
    def __init__(self): self.b = ''
    def ub(self, n, v): self.b += format(v, f'0{n}b')
    def sb(self, n, v): self.b += format(v & ((1 << n) - 1), f'0{n}b')
    def out(self):
        if len(self.b) % 8: self.b += '0' * (8 - len(self.b) % 8)
        return bytes(int(self.b[i:i + 8], 2) for i in range(0, len(self.b), 8))

def nb(v): return (abs(v)).bit_length() + 1

def tag(code, data):
    if len(data) < 63: return struct.pack('<H', (code << 6) | len(data)) + data
    return struct.pack('<H', (code << 6) | 63) + struct.pack('<I', len(data)) + data

def rect(x0, x1, y0, y1):
    n = max(nb(x0), nb(x1), nb(y0), nb(y1))
    w = Bits(); w.ub(5, n)
    for v in (x0, x1, y0, y1): w.sb(n, v)
    return w.out()

def identity():
    w = Bits(); w.ub(1, 0); w.ub(1, 0); w.ub(5, 0); return w.out()

def shape_rect(cid, x, y, wd, ht, rgb):
    x, y, wd, ht = x * TW, y * TW, wd * TW, ht * TW
    styles = bytes([1, 0x00, *rgb, 255]) + bytes([0])
    w = Bits(); w.ub(4, 1); w.ub(4, 0)
    w.ub(1, 0); w.ub(1, 0); w.ub(1, 0); w.ub(1, 1); w.ub(1, 0); w.ub(1, 1)
    m = max(nb(x), nb(y)); w.ub(5, m); w.sb(m, x); w.sb(m, y); w.ub(1, 1)
    def line(dx, dy):
        n = max(nb(dx) if dx else 2, nb(dy) if dy else 2, 2)
        w.ub(1, 1); w.ub(1, 1); w.ub(4, n - 2); w.ub(1, 0)
        if dx: w.ub(1, 0); w.sb(n, dx)
        else: w.ub(1, 1); w.sb(n, dy)
    line(wd, 0); line(0, ht); line(-wd, 0); line(0, -ht)
    w.ub(6, 0)
    return tag(32, struct.pack('<H', cid) + rect(x, x + wd, y, y + ht) + styles + w.out())

def translate(tx, ty):
    tx, ty = tx * TW, ty * TW
    n = max(nb(tx), nb(ty))
    w = Bits(); w.ub(1, 0); w.ub(1, 0); w.ub(5, n); w.sb(n, tx); w.sb(n, ty); return w.out()

def place2(depth, cid, clip_depth=None, name=None, pos=None):
    flags = (1 << 2) | (1 << 1) | ((1 << 6) if clip_depth else 0) | ((1 << 5) if name else 0)
    d = bytes([flags]) + struct.pack('<HH', depth, cid) + (translate(*pos) if pos else identity())
    if name: d += name.encode() + b'\x00'
    if clip_depth: d += struct.pack('<H', clip_depth)
    return tag(26, d)

MASK, CONTENT, CLIP = 1, 2, 3
body = b''
body += tag(69, struct.pack('<I', 0x08))
body += tag(9, bytes([0x22, 0x66, 0xBB]))
body += shape_rect(CONTENT, 0, 0, 260, 180, (0xF2, 0x8C, 0x28))
body += shape_rect(MASK, 60, 40, 120, 90, (0, 0, 0))
# Two frames, so the embedded symbol is a MovieClip with a timeline.
sprite = struct.pack('<HH', CLIP, 2) + place2(1, MASK, 3) + place2(2, CONTENT) + tag(1, b'') + tag(1, b'') + tag(0, b'')
body += tag(39, sprite)
# Named variant: mask shape at its own origin, placed at (60, 40); content
# is a sprite so it can be drawn on its own.
NMASK, NCONTENT, NCLIP = 4, 5, 6
body += shape_rect(NMASK, 0, 0, 120, 90, (0, 0, 0))
body += tag(39, struct.pack('<HH', NCONTENT, 1) + place2(1, CONTENT) + tag(1, b'') + tag(0, b''))
sprite = (struct.pack('<HH', NCLIP, 2) + place2(1, NMASK, 3, 'maskShape', (60, 40))
          + place2(2, NCONTENT, name='content', pos=(30, 20)) + tag(1, b'') + tag(1, b'') + tag(0, b''))
body += tag(39, sprite)
# Same again, but the mask is a sprite holding the rectangle shape.
NMASKSPR, NCLIPSPR = 7, 8
body += tag(39, struct.pack('<HH', NMASKSPR, 1) + place2(1, NMASK) + tag(1, b'') + tag(0, b''))
sprite = (struct.pack('<HH', NCLIPSPR, 2) + place2(1, NMASKSPR, 3, 'maskShape', (60, 40))
          + place2(2, NCONTENT, name='content', pos=(30, 20)) + tag(1, b'') + tag(1, b'') + tag(0, b''))
body += tag(39, sprite)
body += tag(56, struct.pack('<HH', 3, CLIP) + b'TimelineMaskedClip\x00'
            + struct.pack('<H', NCLIP) + b'TimelineMaskedNamed\x00'
            + struct.pack('<H', NCLIPSPR) + b'TimelineMaskedNamedSprite\x00')
body += tag(1, b'') + tag(0, b'')
header = rect(0, 300 * TW, 0, 200 * TW) + struct.pack('<HH', 24 << 8, 1)
data = header + body
out = Path(__file__).with_name('timelineMaskClip.swf')
out.write_bytes(b'FWS' + bytes([10]) + struct.pack('<I', 8 + len(data)) + data)
print('wrote', out)
