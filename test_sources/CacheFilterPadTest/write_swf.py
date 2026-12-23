#!/usr/bin/env python3
"""Build a minimal AVM2 timeline SWF: cacheAsBitmap parents with filtered children."""
import math
import struct
import zlib
from pathlib import Path

# twips
def rect(xmin, xmax, ymin, ymax):
    vals = [xmin, xmax, ymin, ymax]
    nbits = max(v.bit_length() + 1 for v in vals)  # +1 for sign
    nbits = max(nbits, 1)
    bits = f'{nbits:05b}'
    for v in vals:
        bits += format(v & ((1 << nbits) - 1), f'0{nbits}b') if v >= 0 else format((1 << nbits) + v, f'0{nbits}b')
        # signed two's complement
    # redo properly
    bits = f'{nbits:05b}'
    for v in vals:
        if v < 0:
            v = (1 << nbits) + v
        bits += format(v, f'0{nbits}b')
    return bits_to_bytes(bits)

def bits_to_bytes(bits):
    if len(bits) % 8:
        bits += '0' * (8 - len(bits) % 8)
    return bytes(int(bits[i:i+8], 2) for i in range(0, len(bits), 8))

class BitWriter:
    def __init__(self):
        self.bits = ''
    def ub(self, n, v):
        self.bits += format(v, f'0{n}b')
    def sb(self, n, v):
        if v < 0:
            v = (1 << n) + v
        self.bits += format(v & ((1 << n) - 1), f'0{n}b')
    def fb(self, n, v):  # 16.16 fixed as signed n bits? we'll use dedicated fixed
        raise NotImplementedError
    def align(self):
        if len(self.bits) % 8:
            self.bits += '0' * (8 - len(self.bits) % 8)
    def bytes(self):
        self.align()
        return bytes(int(self.bits[i:i+8], 2) for i in range(0, len(self.bits), 8))

def ui8(v):
    return struct.pack('<B', v)
def ui16(v):
    return struct.pack('<H', v)
def ui32(v):
    return struct.pack('<I', v)
def si16(v):
    return struct.pack('<h', v)
def fixed16(v):
    """16.16 little-endian signed fixed."""
    return struct.pack('<i', int(round(v * 65536)))
def fixed8(v):
    """8.8 little-endian."""
    return struct.pack('<h', int(round(v * 256)))

def tag(code, data: bytes) -> bytes:
    if len(data) < 63:
        return ui16((code << 6) | len(data)) + data
    return ui16((code << 6) | 63) + ui32(len(data)) + data

def end_tag():
    return tag(0, b'')

def show_frame():
    return tag(1, b'')

def set_background(rgb):
    r, g, b = rgb
    return tag(9, bytes([r, g, b]))

def file_attributes():
    # AwayFL SWFParser._setFileAttributes reads the first byte as:
    # bit 0 UseNetwork, bit 3 ActionScript3 / doAbc (useAVM1 = !doAbc).
    # This SWF has no ABC; the flag still selects the AVM2 timeline path so
    # playerglobal DisplayObject.updateFilters applies PlaceObject3 filters.
    flags = 0x08  # ActionScript3 / doAbc
    return tag(69, ui32(flags))

def encode_rect(xmin, xmax, ymin, ymax):
    vals = [xmin, xmax, ymin, ymax]
    nbits = 1
    for v in vals:
        # signed bits needed
        if v >= 0:
            nb = v.bit_length() + 1
        else:
            nb = (-v - 1).bit_length() + 1 if v != 0 else 1
            # actually for two's complement, bits needed for v
            nb = max(nb, 1)
        nbits = max(nbits, nb)
    nbits = max(nbits, 2)
    w = BitWriter()
    w.ub(5, nbits)
    for v in vals:
        w.sb(nbits, v)
    w.align()
    return w.bytes()

def matrix(tx=0, ty=0, scale=None, rotate=None):
    """SWF MATRIX. tx/ty in twips. scale is (sx, sy) floats."""
    w = BitWriter()
    if scale is not None:
        w.ub(1, 1)
        # FB 16.16, nScaleBits
        sx, sy = scale
        def to_fb(v):
            return int(round(v * 65536))
        svs = [to_fb(sx), to_fb(sy)]
        nbits = 1
        for v in svs:
            if v >= 0:
                nb = v.bit_length() + 1
            else:
                nb = (abs(v)).bit_length() + 1
            nbits = max(nbits, nb)
        nbits = max(nbits, 17)  # typically at least 16.16 + sign-ish; 22 is common
        # compute properly
        nbits = 0
        for v in svs:
            # signed bits
            if v >= 0:
                nb = v.bit_length() + 1
            else:
                # two's complement bits for v
                nb = (v + (1 << 32)).bit_length()  # wrong
                nb = max((abs(v)).bit_length() + 1, 1)
            nbits = max(nbits, nb, 1)
        nbits = max(nbits, 17)
        w.ub(5, nbits)
        for v in svs:
            w.sb(nbits, v)
    else:
        w.ub(1, 0)
    if rotate is not None:
        w.ub(1, 1)
        # skip, we don't use rotate
        raise NotImplementedError
    else:
        w.ub(1, 0)
    # translate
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

def glow_filter(color_rgb, alpha, blur_x, blur_y, strength, quality, inner=False, knockout=False):
    """FILTER id 2 GLOWFILTER."""
    r, g, b = color_rgb
    data = bytes([2])  # filter id
    data += bytes([r, g, b, int(round(alpha * 255))])  # RGBA
    data += fixed16(blur_x)
    data += fixed16(blur_y)
    data += fixed8(strength)
    # flags: Inner, Knockout, CompositeSource, OnTop? Passes (5 bits)
    # SWF10 GLOWFILTER:
    # Inner UB[1], Knockout UB[1], CompositeSource UB[1], Passes UB[5]
    # CompositeSource should be 1 (normal)
    flags = ((1 if inner else 0) << 7) | ((1 if knockout else 0) << 6) | (1 << 5) | (quality & 0x1f)
    data += bytes([flags])
    return data

def drop_shadow_filter(color_rgb, alpha, blur_x, blur_y, angle_deg, distance, strength, quality, inner=False, knockout=False):
    """FILTER id 0 DROPSHADOWFILTER."""
    import math
    r, g, b = color_rgb
    data = bytes([0])
    data += bytes([r, g, b, int(round(alpha * 255))])
    data += fixed16(blur_x)
    data += fixed16(blur_y)
    # angle in radians as FIXED 16.16
    data += fixed16(math.radians(angle_deg))
    data += fixed16(distance)
    data += fixed8(strength)
    flags = ((1 if inner else 0) << 7) | ((1 if knockout else 0) << 6) | (1 << 5) | (quality & 0x1f)
    data += bytes([flags])
    return data

def filter_list(filters_bytes_list):
    return bytes([len(filters_bytes_list)]) + b''.join(filters_bytes_list)

def place_object3(depth, char_id=None, mtx=None, filters=None, cache_as_bitmap=False, name=None, place_flag_move=False):
    """PlaceObject3 tag 70."""
    # PlaceFlagHasClipActions=0, HasClipDepth=0, HasName=?, HasRatio=0, HasColorTransform=0,
    # HasMatrix=?, HasCharacter=?, Move=?
    # PlaceFlag2: HasImage=0, HasClassName=0, HasCacheAsBitmap=?, HasBlendMode=0, HasFilterList=?,
    # HasVisible? Reserved, OpaqueBackground? 
    # Order of flags in first byte (from MSB):
    # HasClipActions, HasClipDepth, HasName, HasRatio, HasColorTransform, HasMatrix, HasCharacter, Move
    has_name = name is not None
    has_matrix = mtx is not None
    has_char = char_id is not None
    flags1 = ((1 if has_name else 0) << 5) | ((1 if has_matrix else 0) << 2) | ((1 if has_char else 0) << 1) | (1 if place_flag_move else 0)
    # second byte PlaceFlag2 (from MSB):
    # HasOpaqueBackground, HasVisible, Reserved, Reserved, HasCacheAsBitmap, HasBlendMode, HasFilterList, HasClassName
    # Wait, SWF10 PlaceObject3 FlagBits2:
    # Bit0 HasFilterList? Let me look up carefully.

    # From SWF spec PlaceObject3:
    # PlaceFlagHasClipActions UB[1]
    # PlaceFlagHasClipDepth UB[1]
    # PlaceFlagHasName UB[1]
    # PlaceFlagHasRatio UB[1]
    # PlaceFlagHasColorTransform UB[1]
    # PlaceFlagHasMatrix UB[1]
    # PlaceFlagHasCharacter UB[1]
    # PlaceFlagMove UB[1]
    # Reserved UB[3]
    # PlaceFlagHasImage UB[1]
    # PlaceFlagHasClassName UB[1]
    # PlaceFlagHasCacheAsBitmap UB[1]
    # PlaceFlagHasBlendMode UB[1]
    # PlaceFlagHasFilterList UB[1]
    #
    # That's 8 + 8 bits. First byte as above. Second byte:
    # bits 7-5 Reserved, bit 4 HasImage, bit 3 HasClassName, bit 2 HasCacheAsBitmap, bit 1 HasBlendMode, bit 0 HasFilterList
    has_filters = filters is not None
    flags2 = ((1 if cache_as_bitmap else 0) << 2) | ((1 if has_filters else 0) << 0)

    data = bytes([flags1, flags2])
    data += ui16(depth)
    if has_char:
        data += ui16(char_id)
    if has_matrix:
        data += mtx
    # Field order: Name, then FilterList, then BitmapCache
    if has_name:
        data += name.encode('utf-8') + b'\x00'
    if has_filters:
        data += filters
    if cache_as_bitmap:
        data += bytes([1])  # BitmapCache UI8, 1 = on
    return tag(70, data)

def place_object2(depth, char_id, mtx, name=None):
    # flags: HasName bit5, HasMatrix bit2, HasCharacter bit1
    has_name = name is not None
    flags = ((1 if has_name else 0) << 5) | (1 << 2) | (1 << 1)
    data = bytes([flags]) + ui16(depth) + ui16(char_id) + mtx
    if has_name:
        data += name.encode('utf-8') + b'\x00'
    return tag(26, data)

def define_shape3_rect(char_id, x, y, w, h, fill_rgb, alpha=255):
    """DefineShape3 (tag 32) axis-aligned rectangle, coordinates in twips, local."""
    # ShapeWithStyle: FillStyleArray, LineStyleArray, then shape records
    # FillStyleArray: count, then FillStyle (type 0x00 solid RGBA)
    r, g, b = fill_rgb
    fill_styles = bytes([1]) + bytes([0x00, r, g, b, alpha])  # count=1, solid
    line_styles = bytes([0])  # none

    x0, y0, x1, y1 = x, y, x + w, y + h
    # Shape records:
    # Style change: move to (x0,y0), fillStyle0/1, then 4 straight edges
    # Need NumFillBits, NumLineBits
    num_fill_bits = 1
    num_line_bits = 0

    sw = BitWriter()
    # after styles, UB[4] NumFillBits, UB[4] NumLineBits
    sw.ub(4, num_fill_bits)
    sw.ub(4, num_line_bits)

    # STYLECHANGERECORD: TypeFlag=0, StateNewStyles=0, StateLineStyle=0, StateFillStyle1=1, StateFillStyle0=0, StateMoveTo=1
    sw.ub(1, 0)  # TypeFlag
    sw.ub(1, 0)  # NewStyles
    sw.ub(1, 0)  # LineStyle
    sw.ub(1, 1)  # FillStyle1
    sw.ub(1, 0)  # FillStyle0
    sw.ub(1, 1)  # MoveTo
    # MoveBits
    def sbits(v):
        if v >= 0:
            return v.bit_length() + 1
        return (abs(v)).bit_length() + 1
    mb = max(sbits(x0), sbits(y0), 1)
    sw.ub(5, mb)
    sw.sb(mb, x0)
    sw.sb(mb, y0)
    # FillStyle1
    sw.ub(num_fill_bits, 1)

    def straight(dx, dy):
        # TypeFlag=1, StraightFlag=1
        sw.ub(1, 1)
        sw.ub(1, 1)
        nb = max(sbits(dx) if dx else 1, sbits(dy) if dy else 1, 2)
        # NumBits is stored as nBits-2
        sw.ub(4, nb - 2)
        if dx != 0 and dy != 0:
            sw.ub(1, 1)  # GeneralLineFlag
            sw.sb(nb, dx)
            sw.sb(nb, dy)
        elif dx != 0:
            sw.ub(1, 0)
            sw.ub(1, 0)  # VertLineFlag=0 horiz
            sw.sb(nb, dx)
        else:
            sw.ub(1, 0)
            sw.ub(1, 1)  # vertical
            sw.sb(nb, dy)

    straight(w, 0)
    straight(0, h)
    straight(-w, 0)
    straight(0, -h)
    # ENDSHAPERECORD: TypeFlag=0, all 5 states 0
    sw.ub(6, 0)
    sw.align()

    shape_with_style = fill_styles + line_styles + sw.bytes()
    # DefineShape3: ShapeId UI16, ShapeBounds RECT, Shapes SHAPEWITHSTYLE
    body = ui16(char_id) + encode_rect(x0, x1, y0, y1) + shape_with_style
    return tag(32, body)

def define_sprite(char_id, frame_tags: bytes, frame_count=1):
    body = ui16(char_id) + ui16(frame_count) + frame_tags + end_tag()
    return tag(39, body)

# Character IDs
ID_RED = 1
ID_GREEN = 2
ID_BLUE = 3
ID_YELLOW = 4
ID_GLOW_CHILD = 10
ID_CAB_PARENT = 11
ID_SCALED_CHILD = 20
ID_CAB_SCALED = 21
ID_GRANDCHILD = 30
ID_MID = 31
ID_CAB_DEEP = 32
ID_SHADOW_CHILD = 40
ID_CAB_SHADOW = 41

# shapes 80x40 px = 1600x800 twips, origin at 0,0
TW = 20
red = define_shape3_rect(ID_RED, 0, 0, 80*TW, 40*TW, (220, 40, 40))
green = define_shape3_rect(ID_GREEN, 0, 0, 160*TW, 80*TW, (40, 180, 60))  # will be scaled 0.5
blue = define_shape3_rect(ID_BLUE, 0, 0, 80*TW, 40*TW, (40, 80, 220))
yellow = define_shape3_rect(ID_YELLOW, 0, 0, 60*TW, 30*TW, (240, 200, 40))

# Filters must sit on MovieClip instances (DefineSprite placements), not on
# the raw DefineShape instance: AwayFL's scene Sprite path has only a stub
# updateFilters, while playerglobal MovieClip adapters apply them.

# 1) cabGlow: cacheAsBitmap parent, child MovieClip with GlowFilter blur 98
glow_fl = filter_list([glow_filter((255, 255, 255), 1.0, 98, 98, 1.5, 1)])
glow_child = define_sprite(ID_GLOW_CHILD, place_object2(1, ID_RED, matrix(0, 0)) + show_frame())
cab_parent = define_sprite(ID_CAB_PARENT, place_object3(1, ID_GLOW_CHILD, matrix(0, 0), filters=glow_fl, name='glowChild') + show_frame())

# 2) cabScaled: cached parent, child scaled 0.5 with GlowFilter blur 80
glow80 = filter_list([glow_filter((255, 255, 255), 1.0, 80, 80, 1.4, 1)])
scaled_child = define_sprite(ID_SCALED_CHILD, place_object2(1, ID_GREEN, matrix(0, 0)) + show_frame())
cab_scaled = define_sprite(ID_CAB_SCALED, place_object3(1, ID_SCALED_CHILD, matrix(0, 0, scale=(0.5, 0.5)), filters=glow80, name='scaledChild') + show_frame())

# 3) cabDeep: cached parent -> mid (no cache) -> grandchild with GlowFilter blur 80
glow80b = filter_list([glow_filter((255, 255, 255), 1.0, 80, 80, 1.4, 1)])
grandchild = define_sprite(ID_GRANDCHILD, place_object2(1, ID_BLUE, matrix(0, 0)) + show_frame())
mid = define_sprite(ID_MID, place_object3(1, ID_GRANDCHILD, matrix(0, 0), filters=glow80b, name='grandChild') + show_frame())
cab_deep = define_sprite(ID_CAB_DEEP, place_object2(1, ID_MID, matrix(0, 0), name='mid') + show_frame())

# 4) cabShadow: cached parent, child with DropShadow blur 16, distance 20, angle 45, quality 2
ds = filter_list([drop_shadow_filter((0, 0, 0), 1.0, 16, 16, 45, 20, 1.0, 2)])
shadow_child = define_sprite(ID_SHADOW_CHILD, place_object2(1, ID_YELLOW, matrix(0, 0)) + show_frame())
cab_shadow = define_sprite(ID_CAB_SHADOW, place_object3(1, ID_SHADOW_CHILD, matrix(0, 0), filters=ds, name='shadowChild') + show_frame())

# Stage layout (550x400 to match harness default-ish, or 720x400)
# Positions in twips. Leave room for glow (~100px)
# Red cab+glow at (120, 110), then bobbed in y on the following frames
# Green scaled at (380, 110)
# Blue deep at (120, 280)
# Yellow shadow at (380, 280)

BOB_FRAMES = 24
BOB_AMP = 20  # pixels
BOB_X = 120
BOB_Y = 110

def bob_y(i):
    return BOB_Y + math.sin(2 * math.pi * i / BOB_FRAMES) * BOB_AMP

frame = b''
frame += place_object3(1, ID_CAB_PARENT, matrix(BOB_X*TW, int(round(bob_y(0)*TW))), cache_as_bitmap=True, name='cabGlow')
frame += place_object3(2, ID_CAB_SCALED, matrix(380*TW, 110*TW), cache_as_bitmap=True, name='cabScaled')
frame += place_object3(3, ID_CAB_DEEP, matrix(120*TW, 280*TW), cache_as_bitmap=True, name='cabDeep')
frame += place_object3(4, ID_CAB_SHADOW, matrix(380*TW, 280*TW), cache_as_bitmap=True, name='cabShadow')
frame += show_frame()
# Translate cabGlow only (PlaceFlagMove + matrix). The other clips stay put.
for i in range(1, BOB_FRAMES):
    frame += place_object3(1, mtx=matrix(BOB_X*TW, int(round(bob_y(i)*TW))), place_flag_move=True)
    frame += show_frame()

# Stage 550x400
width, height = 550, 400
header_rect = encode_rect(0, width*TW, 0, height*TW)
frame_rate = ui16(24 << 8)  # 24.0 fps, 8.8 if we pack as UI8.UI8: high byte integer? 
# FrameRate is UI16 8.8 little endian: 24.0 = 24<<8 = 0x1800, stored LE as 00 18
tags = file_attributes() + set_background((34, 102, 187))  # #2266bb
tags += red + green + blue + yellow
tags += glow_child + cab_parent
tags += scaled_child + cab_scaled
tags += grandchild + mid + cab_deep
tags += shadow_child + cab_shadow
tags += frame + end_tag()

# Uncompressed first, then zlib
body = header_rect + frame_rate + ui16(BOB_FRAMES) + tags  # looping bob on cabGlow
file_len = 8 + len(body)
# we'll compress
comp = zlib.compress(body)
# CWS header
out = b'CWS' + bytes([10]) + ui32(file_len) + comp  # SWF version 10 for PlaceObject3 cache+filters
Path(__file__).resolve().parent.joinpath('cacheFilterPadTest.swf').write_bytes(out)
print('wrote', file_len, 'uncompressed,', len(out), 'compressed')
