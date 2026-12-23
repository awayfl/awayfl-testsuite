#!/usr/bin/env python3
"""Write imageDisposalAvm1Test.swf: AVM1 (SWF 8) BitmapData disposal cases.

Each BitmapData has a unique size (130 + n) x (80 + n) for case n.
(The timeline variables are nulled rather than deleted: delete did not
remove them in the player at the time of writing.)
Frame 1 creates the cases, stops, and sets _root.onMouseDown and
_root.onEnterFrame. The release runs on the third enterFrame, or on the first
click if that comes earlier, and only once. An empty _root.onMouseMove makes the player drop the clips it
kept from the click once the pointer moves.
  1 attached to a clip, clip removed and variable set to null -> expect cleared
  2 attached to a clip that stays                         -> expect kept
  3 dispose() then clip removed                           -> expect cleared
  4 beginBitmapFill, then clear() and variable set to null    -> expect cleared
  5 beginBitmapFill, variable set to null, drawing kept       -> expect kept
"""
import struct, os

def s(v): return b'\x00' + v.encode() + b'\x00'
def i(v): return b'\x07' + struct.pack('<i', v)
def bo(v): return b'\x05' + (b'\x01' if v else b'\x00')
def null(): return b'\x02'
def push(*items): d = b''.join(items); return b'\x96' + struct.pack('<H', len(d)) + d
GETVAR, SETVAR, GETMEM, SETMEM = b'\x1c', b'\x1d', b'\x4e', b'\x4f'
ADD2, EQUALS2, NOT, RETURN = b'\x47', b'\x49', b'\x12', b'\x3e'
CALLMETH, NEWMETH, POP, DELETE2, TRACE, STOP = b'\x52', b'\x53', b'\x17', b'\x3b', b'\x26', b'\x07'

def call(obj, meth, *args):
    # args pushed last-first, then count, object, method name
    return push(*reversed(args), i(len(args)), s(obj)) + GETVAR + push(s(meth)) + CALLMETH + POP

def call_root(meth, *args):
    return push(*reversed(args), i(len(args)), s('_root')) + GETVAR + push(s(meth)) + CALLMETH + POP

def new_bd(var, n, color):
    return (push(s(var), i(color), bo(True), i(80 + n), i(130 + n), i(4), s('flash')) + GETVAR
            + push(s('display')) + GETMEM + push(s('BitmapData')) + NEWMETH + SETVAR)

def set_prop(obj, prop, v):
    return push(s(obj)) + GETVAR + push(s(prop), i(v)) + SETMEM

def attach(clip, var):
    return push(i(1), s(var)) + GETVAR + push(i(2), s(clip)) + GETVAR + push(s('attachBitmap')) + CALLMETH + POP

def fill(clip, var):
    c = push(s(var)) + GETVAR + push(i(1), s(clip)) + GETVAR + push(s('beginBitmapFill')) + CALLMETH + POP
    c += call(clip, 'moveTo', i(0), i(0))
    for x, y in ((200, 0), (200, 120), (0, 120), (0, 0)):
        c += call(clip, 'lineTo', i(x), i(y))
    c += call(clip, 'endFill')
    return c

def trace(msg): return push(s(msg)) + TRACE

frame1 = b''
for n, color in ((1, -48060), (2, -12255420), (3, -12303105), (4, -22016), (5, -16711800)):
    frame1 += new_bd('bm%d' % n, n, color)
    frame1 += call_root('createEmptyMovieClip', s('mc%d' % n), i(n))
    frame1 += set_prop('mc%d' % n, '_x', 20 + (n - 1) * 260)
    frame1 += set_prop('mc%d' % n, '_y', 60)
    frame1 += fill('mc%d' % n, 'bm%d' % n) if n >= 4 else attach('mc%d' % n, 'bm%d' % n)
frame1 += trace('IDT1 ready')

# the release runs inside a function, so every variable is reached through _root
def root_call(name, meth):
    return push(i(0), s('_root')) + GETVAR + push(s(name)) + GETMEM + push(s(meth)) + CALLMETH + POP

def root_null(name):
    return push(s('_root')) + GETVAR + push(s(name), null()) + SETMEM

# run once: if (_root.idtDone) return; _root.idtDone = true;
release = push(s('_root')) + GETVAR + push(s('idtDone')) + GETMEM + NOT
release += b'\x9d' + struct.pack('<Hh', 2, 1) + RETURN
release += push(s('_root')) + GETVAR + push(s('idtDone'), bo(True)) + SETMEM
release += trace('IDT1 step 1 begin')
release += root_call('mc1', 'removeMovieClip') + root_null('bm1')
release += root_call('bm3', 'dispose') + root_call('mc3', 'removeMovieClip') + root_null('bm3')
release += root_call('mc4', 'clear') + root_null('bm4')
release += root_null('bm5')
release += trace('IDT1 step 1')
# one click only
release += root_null('onMouseDown')

frame1 += push(s('idtDone'), bo(False)) + SETVAR
frame1 += push(s('idtFrame'), i(0)) + SETVAR

# _root.idtRelease = function () { release }
frame1 += push(s('_root')) + GETVAR + push(s('idtRelease'))
frame1 += b'\x9b' + struct.pack('<H', 5) + b'\x00' + struct.pack('<HH', 0, len(release)) + release
frame1 += SETMEM

# _root.onMouseDown = _root.idtRelease
frame1 += push(s('_root')) + GETVAR + push(s('onMouseDown'))
frame1 += push(s('_root')) + GETVAR + push(s('idtRelease')) + GETMEM
frame1 += SETMEM

# _root.onEnterFrame: count frames, call _root.idtRelease() on the third
enter = push(s('_root')) + GETVAR + push(s('idtFrame'))
enter += push(s('_root')) + GETVAR + push(s('idtFrame')) + GETMEM
enter += push(i(1)) + ADD2 + SETMEM
call_release = push(i(0), s('_root')) + GETVAR + push(s('idtRelease')) + CALLMETH + POP
enter += push(s('_root')) + GETVAR + push(s('idtFrame')) + GETMEM + push(i(3)) + EQUALS2 + NOT
enter += b'\x9d' + struct.pack('<Hh', 2, len(call_release)) + call_release
frame1 += push(s('_root')) + GETVAR + push(s('onEnterFrame'))
frame1 += b'\x9b' + struct.pack('<H', 5) + b'\x00' + struct.pack('<HH', 0, len(enter)) + enter
frame1 += SETMEM

# The player keeps the clips it collected for the last mouse event until the next mouse event of a type
# that has a listener, so a clip removed by the click stays referenced until then. An empty onMouseMove
# listener lets the pointer moving after the click drop them.
frame1 += push(s('_root')) + GETVAR + push(s('onMouseMove'))
frame1 += b'\x9b' + struct.pack('<H', 5) + b'\x00' + struct.pack('<HH', 0, 0)
frame1 += SETMEM
frame1 += STOP

def tag(code, data):
    if len(data) < 63: return struct.pack('<H', (code << 6) | len(data)) + data
    return struct.pack('<HI', (code << 6) | 63, len(data)) + data

def rect(w, h):
    nb = 16; bits = format(nb, '05b') + ''.join(format(v, '0%db' % nb) for v in (0, w * 20, 0, h * 20))
    bits += '0' * (-len(bits) % 8)
    return bytes(int(bits[k:k + 8], 2) for k in range(0, len(bits), 8))

body = rect(1600, 900) + struct.pack('<HH', 24 << 8, 1)
body += tag(9, b'\xff\xff\xff')
body += tag(12, frame1 + b'\x00') + tag(1, b'') + tag(0, b'')
swf = b'FWS' + bytes([8]) + struct.pack('<I', len(body) + 8) + body
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'imageDisposalAvm1Test.swf')
open(out, 'wb').write(swf)
print('wrote', out, len(swf))
