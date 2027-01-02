#!/usr/bin/env python3
# Injects zero-frame sprites into a compiled SWF. Reuses the SWF parsing and
# tag helpers from awayfl-testsuite's VideoEmbeddedTest/embed.py.
import struct, sys, zlib

def tag(code, body=b''):
    if len(body) < 63 and code != 39: return struct.pack('<H', code << 6 | len(body)) + body
    return struct.pack('<HI', code << 6 | 63, len(body)) + body

swf = sys.argv[1]
raw = open(swf, 'rb').read()
body = zlib.decompress(raw[8:]) if raw[:3] == b'CWS' else raw[8:]
hdr = (5 + 4 * (body[0] >> 3) + 7) // 8 + 4
tags = []; p = hdr
while p < len(body):
    h, = struct.unpack_from('<H', body, p); c = h >> 6; n = h & 63; q = p + 2
    if n == 63: n, = struct.unpack_from('<I', body, q); q += 4
    tags.append((c, body[q:q+n])); p = q + n

# DefineSprite: id, FrameCount, control tags, End.
# 600 and 601 have FrameCount 0 and no ShowFrame; 602 is a one-frame control.
extra = [
    (39, struct.pack('<HH', 600, 0) + tag(0)),
    (39, struct.pack('<HH', 601, 0) + tag(0)),
    (39, struct.pack('<HH', 602, 1) + tag(1) + tag(0)),
]
placements = []
for depth, (cid, name) in enumerate([(600, b'placedZero'), (601, b'placedUnlinked'), (602, b'placedOne')], 100):
    # PlaceObject2: HasCharacter | HasName
    placements.append((26, struct.pack('<BHH', 0x22, depth, cid) + name + b'\0'))

has_symbols = any(c == 76 for c, _ in tags)
out = []; placed = False; defined = False
for c, b in tags:
    if c == 82 and not defined:
        out += extra; defined = True
    if c == 76:
        n, = struct.unpack_from('<H', b, 0)
        b = struct.pack('<H', n + 1) + b[2:] + struct.pack('<H', 600) + b'ZeroClip\0'
    if c == 1 and not placed:
        if not has_symbols:
            raise SystemExit('no SymbolClass tag')
        out += placements; placed = True
    out.append((c, b))
assert defined and placed
data = body[:hdr] + b''.join(tag(c, b) for c, b in out)
open(swf, 'wb').write(b'CWS' + raw[3:4] + struct.pack('<I', len(data) + 8) + zlib.compress(data, 9))
print('injected', swf, [(c, len(b)) for c, b in out])
