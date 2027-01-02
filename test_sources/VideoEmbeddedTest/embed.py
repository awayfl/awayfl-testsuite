#!/usr/bin/env python3
# Injects a timeline sprite holding embedded video streams into a compiled SWF.
import struct, sys, zlib

def flv_frames(path):
    d = open(path, 'rb').read(); p = 13; out = []; codec = 0
    while p + 11 < len(d):
        n = int.from_bytes(d[p+1:p+4], 'big'); b = d[p+11:p+11+n]
        if d[p] == 9:
            codec = b[0] & 15
            out.append(b[2:] if codec in (4, 5) else b[1:])
        p += 15 + n
    return codec, out

def tag(code, body):
    if len(body) < 63 and code != 39: return struct.pack('<H', code << 6 | len(body)) + body
    return struct.pack('<HI', code << 6 | 63, len(body)) + body

def matrix(tx, ty):
    bits = '00'
    n = max(abs(tx).bit_length(), abs(ty).bit_length()) + 1
    bits += format(n, '05b') + format(tx, '0%db' % n) + format(ty, '0%db' % n)
    bits += '0' * (-len(bits) % 8)
    return int(bits, 2).to_bytes(len(bits) // 8, 'big')

swf, = sys.argv[1:2]
raw = open(swf, 'rb').read()
body = zlib.decompress(raw[8:]) if raw[:3] == b'CWS' else raw[8:]
hdr = (5 + 4 * (body[0] >> 3) + 7) // 8 + 4
tags = []; p = hdr
while p < len(body):
    h, = struct.unpack_from('<H', body, p); c = h >> 6; n = h & 63; q = p + 2
    if n == 63: n, = struct.unpack_from('<I', body, q); q += 4
    tags.append((c, body[q:q+n])); p = q + n

W, H = 128, 96
streams = [flv_frames(f) for f in sys.argv[2:]]
count = len(streams[0][1])
extra = []; sprite = b''
for i, (codec, fr) in enumerate(streams):
    extra.append(tag(60, struct.pack('<HHHHBB', 100 + i, len(fr), W, H, 0, codec)))
for f in range(count):
    for i, (codec, fr) in enumerate(streams):
        sprite += tag(61, struct.pack('<HH', 100 + i, f) + fr[f])
        if f == 0:
            sprite += tag(26, struct.pack('<BHH', 0x36, i + 1, 100 + i) + matrix(i * W * 20, 0) + struct.pack('<H', 0) + b'v%d\0' % i)
        else:
            sprite += tag(26, struct.pack('<BHH', 0x11, i + 1, f))
    sprite += tag(1, b'')
extra.append(tag(39, struct.pack('<HH', 200, count) + sprite + tag(0, b'')))

out = body[:hdr]; placed = False
for c, b in tags:
    if c == 82 and not placed:
        out += b''.join(extra); placed = True
    if c == 76:
        n, = struct.unpack_from('<H', b, 0)
        b = struct.pack('<H', n + 1) + b[2:] + struct.pack('<H', 200) + b'EmbeddedClip\0'
    out += tag(c, b)
open(swf, 'wb').write(b'CWS' + raw[3:4] + struct.pack('<I', len(out) + 8) + zlib.compress(out, 9))
