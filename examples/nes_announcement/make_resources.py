#!/usr/bin/env python3
"""Generates the binary resources of the NES announcement demo.

    python3 make_resources.py

writes resources/demo.chr (the 8 KB tile set) and resources/screen.bin (both
nametables with their attribute tables) and prints the DATA tables that are
pasted into demo.bas (note periods, sine wave).

The small 6x7 font comes from examples/nes_sfx/ascii.chr. The big letters are
that font scaled up two times, with a shadow and a two-tone fill.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = os.path.join(HERE, '..', 'nes_sfx', 'ascii.chr')

# ---------------------------------------------------------------- tile helpers

def font_glyph(font, n):
    """Returns tile n of the font as 8 rows of 8 pixels (0 = clear, 3 = set)."""
    rows = []
    for r in range(8):
        lo, hi = font[n * 16 + r], font[n * 16 + 8 + r]
        rows.append([((lo >> (7 - b)) & 1) | (((hi >> (7 - b)) & 1) << 1) for b in range(8)])
    return rows

def encode(px):
    """Encodes 8x8 pixels (values 0-3) as a 16 byte NES tile."""
    lo = bytearray(8)
    hi = bytearray(8)
    for y in range(8):
        for x in range(8):
            v = px[y][x]
            lo[y] |= (v & 1) << (7 - x)
            hi[y] |= ((v >> 1) & 1) << (7 - x)
    return bytes(lo) + bytes(hi)

def blank():
    return [[0] * 8 for _ in range(8)]

# ---------------------------------------------------------------- big letters

BIG_CHARS = ' ABCDEFGHIJKLMNOPQRSTUVWXYZ!.=-,'   # index = position in this string
BIG_BASE = 64                                    # first tile of the big font

def big_char(font, ch):
    """Returns a 16x16 pixel grid for the character (0-3)."""
    g = font_glyph(font, ord(ch) - 32)
    body = [[0] * 16 for _ in range(16)]
    for y in range(7):
        for x in range(8):
            if g[y][x]:
                for dy in range(2):
                    for dx in range(2):
                        # light top half, darker bottom half
                        body[y * 2 + dy][x * 2 + dx] = 3 if y * 2 + dy < 7 else 2
    out = [row[:] for row in body]
    for y in range(16):
        for x in range(16):
            if body[y][x] == 0 and y > 0 and x > 0 and body[y - 1][x - 1] != 0:
                out[y][x] = 1   # shadow
    return out

def tiles_of(grid16):
    """Splits 16x16 pixels into 4 tiles in column-major order: TL, BL, TR, BR."""
    out = []
    for tx in range(2):
        for ty in range(2):
            out.append([[grid16[ty * 8 + y][tx * 8 + x] for x in range(8)] for y in range(8)])
    return out

# ---------------------------------------------------------------- tile layout

TILE_BAND = 192     # solid bar, also the target of the sprite 0 hit
TILE_STAR = 193     # 193-196: four kinds of stars
TILE_STRIPE = 197   # diagonal stripes of the floor
TILE_FLOOR = 198    # plain strip below the stripes

SPR_SOLID = 64      # sprite 0
SPR_TWINKLE = 65    # 65-67: twinkling star frames

def pixels(rows):
    return [[int(c) for c in r] for r in rows]

def build_chr(font):
    bg = bytearray(4096)
    spr = bytearray(4096)
    # Small font, tiles 0-63 = ASCII 32-95, as in the original file
    bg[0:64 * 16] = font[0:64 * 16]
    # Sprite font with a shadow
    for n in range(64):
        g = font_glyph(font, n)
        t = [[0] * 8 for _ in range(8)]
        for y in range(8):
            for x in range(8):
                if g[y][x]:
                    t[y][x] = 3
                elif y > 0 and x > 0 and g[y - 1][x - 1]:
                    t[y][x] = 1
        spr[n * 16:n * 16 + 16] = encode(t)
    # Big font
    for i, ch in enumerate(BIG_CHARS):
        for k, t in enumerate(tiles_of(big_char(font, ch))):
            n = BIG_BASE + i * 4 + k
            bg[n * 16:n * 16 + 16] = encode(t)
    # Scenery
    def put(tbl, n, px):
        tbl[n * 16:n * 16 + 16] = encode(px)
    put(bg, TILE_BAND, [[2] * 8 for _ in range(8)])
    put(bg, TILE_STAR + 0, pixels(['00000000', '00000000', '00000000', '00000000',
                                   '00000000', '00300000', '00000000', '00000000']))
    put(bg, TILE_STAR + 1, pixels(['00000000', '00000200', '00000000', '00000000',
                                   '00000000', '00000000', '00000000', '00000000']))
    put(bg, TILE_STAR + 2, pixels(['00000000', '00000000', '00000000', '00000000',
                                   '00000000', '00000000', '00001000', '00000000']))
    put(bg, TILE_STAR + 3, pixels(['00000000', '00000000', '00020000', '00232000',
                                   '00020000', '00000000', '00000000', '00000000']))
    put(bg, TILE_STRIPE, [[2 if (x + y) % 8 < 4 else 1 for x in range(8)] for y in range(8)])
    put(bg, TILE_FLOOR, [[1] * 8 for _ in range(8)])
    # Sprites: sprite 0 and the twinkling star
    put(spr, SPR_SOLID, [[1] * 8 for _ in range(8)])
    put(spr, SPR_TWINKLE + 0, pixels(['00000000', '00000000', '00000000', '00030000',
                                      '00000000', '00000000', '00000000', '00000000']))
    put(spr, SPR_TWINKLE + 1, pixels(['00000000', '00000000', '00020000', '00232000',
                                      '00020000', '00000000', '00000000', '00000000']))
    put(spr, SPR_TWINKLE + 2, pixels(['00030000', '00030000', '00020000', '33232330',
                                      '00020000', '00030000', '00030000', '00000000']))
    return bytes(bg + spr)

# ---------------------------------------------------------------- nametables

BAND_ROW = 14
SCROLLER_ROW = 22       # two rows tall, streamed by the program
FLOOR_ROW = 27

def build_screen():
    rnd = random.Random(2026)
    nts = []
    for nt in range(2):
        tiles = [[0] * 32 for _ in range(30)]
        attr = [[0] * 16 for _ in range(15)]    # 2x2 blocks, filled in below

        def text(row, col, s):
            for i, c in enumerate(s):
                tiles[row][col + i] = ord(c) - 32

        def big(row, col, s):
            for i, c in enumerate(s):
                base = BIG_BASE + BIG_CHARS.index(c) * 4
                tiles[row][col + i * 2] = base
                tiles[row + 1][col + i * 2] = base + 1
                tiles[row][col + i * 2 + 1] = base + 2
                tiles[row + 1][col + i * 2 + 1] = base + 3

        def pal(row, col, rows, cols, p):
            for r in range(row // 2, (row + rows + 1) // 2):
                for c in range(col // 2, (col + cols + 1) // 2):
                    attr[r][c] = p

        # Stars: sparse, never on the rows with text or on the bar
        for row in range(30):
            if row in (BAND_ROW, SCROLLER_ROW, SCROLLER_ROW + 1, FLOOR_ROW, FLOOR_ROW + 1):
                continue
            if nt == 0 and 2 <= row <= 13 and row not in (0, 1):
                # keep the title area clear, stars only at the sides
                cols = [c for c in range(32) if c < 6 or c > 25]
            else:
                cols = range(32)
            for col in cols:
                if row < 15 and nt == 1:
                    continue
                if rnd.random() < (0.035 if row < 15 else 0.06):
                    tiles[row][col] = TILE_STAR + rnd.randrange(4)
        for col in range(32):
            tiles[BAND_ROW][col] = TILE_BAND
            tiles[FLOOR_ROW][col] = TILE_STRIPE
            tiles[FLOOR_ROW + 1][col] = TILE_FLOOR
        if nt == 0:
            big(2, 8, 'XC=BASIC');   pal(2, 8, 2, 16, 1)
            big(8, 13, 'NES');       pal(8, 12, 2, 8, 2)
            text(12, 10, 'XC-BASIC.NET')
        pal(SCROLLER_ROW, 0, 2, 32, 3)
        nts.append((tiles, attr))

    out = bytearray()
    for tiles, attr in nts:
        for row in tiles:
            out += bytes(row)
        # attribute byte: 4x4 tiles, 2 bits per 2x2 block (TL, TR, BL, BR)
        for by in range(8):
            for bx in range(8):
                def a(r, c):
                    return attr[r][c] if r < 15 else 0
                v = (a(by * 2, bx * 2) | (a(by * 2, bx * 2 + 1) << 2)
                     | (a(by * 2 + 1, bx * 2) << 4) | (a(by * 2 + 1, bx * 2 + 1) << 6))
                out.append(v)
    return bytes(out)

# ---------------------------------------------------------------- tables for demo.bas

NOTE_NAMES = ['C', 'CS', 'D', 'DS', 'E', 'F', 'FS', 'G', 'GS', 'A', 'AS', 'B']
FIRST_MIDI = 33     # note index 1 = A1

def note_table():
    """Pulse timer values by note index (0 is unused)."""
    vals = [0]
    for midi in range(FIRST_MIDI, FIRST_MIDI + 55):
        f = 440.0 * 2 ** ((midi - 69) / 12.0)
        vals.append(int(round(1789773.0 / (16 * f) - 1)))
    return vals

def note_consts():
    out = []
    for midi in range(FIRST_MIDI, FIRST_MIDI + 55):
        name = NOTE_NAMES[midi % 12]
        if len(name) == 1:
            out.append((name + str(midi // 12 - 1), midi - FIRST_MIDI + 1))
    return out

def sine_table(amp):
    return [int(round(amp * math.sin(2 * math.pi * i / 64))) + amp for i in range(64)]

def main():
    font = open(FONT, 'rb').read()
    os.makedirs(os.path.join(HERE, 'resources'), exist_ok=True)
    chr_data = build_chr(font)
    assert len(chr_data) == 8192
    open(os.path.join(HERE, 'resources', 'demo.chr'), 'wb').write(chr_data)
    screen = build_screen()
    assert len(screen) == 2048
    open(os.path.join(HERE, 'resources', 'screen.bin'), 'wb').write(screen)
    if '--tables' in sys.argv:
        print('\n'.join('CONST %s = %d' % c for c in note_consts()))
        t = note_table()
        for i in range(0, len(t), 8):
            print('DATA AS WORD ' + ', '.join(str(v) for v in t[i:i + 8]))
        m = [BIG_CHARS.index(chr(a)) if chr(a) in BIG_CHARS else 0 for a in range(32, 96)]
        for i in range(0, 64, 16):
            print('DATA AS BYTE ' + ', '.join(str(v) for v in m[i:i + 16]))
        s = sine_table(7)
        for i in range(0, 64, 16):
            print('DATA AS BYTE ' + ', '.join(str(v) for v in s[i:i + 16]))

main()
